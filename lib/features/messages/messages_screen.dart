import 'dart:convert';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/constants/limits.dart';
import '../../core/pictogram_image.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/models/note.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/visual_message.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import '../../data/seed/quick_messages.dart';
import '../../data/sentence_grammar.dart';
import '../../data/sentence_words.dart';
import '../../data/sync/sync_service.dart';
import '../boards/pictogram_picker.dart';
import '../notes/notes_screen.dart';
import '../parent/space/parent_space_widgets.dart';
import '../parent/voice_recorder_sheet.dart';
import 'message_view.dart';

/// Ouvre « Envoyer un message » pour un enfant (parent ou thérapeute).
Future<void> openMessages(
  BuildContext context,
  ChildKey key, {
  required String childName,
  required String language,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ParentSpace(
        child: MessagesScreen(
          childKey: key,
          childName: childName,
          childLanguage: language,
        ),
      ),
    ),
  );
}

/// « Envoyer un message » : 1 à 4 pictogrammes, un aperçu, l'envoi vers la
/// tablette de l'enfant ; et l'historique (envoyés, vus, réponses).
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({
    super.key,
    required this.childKey,
    required this.childName,
    required this.childLanguage,
  });

  final ChildKey childKey;
  final String childName;

  /// L'aperçu est dans la langue de l'enfant, comme sur sa tablette.
  final String childLanguage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final replies = ref.watch(newRepliesCountProvider(childKey));
    return DefaultTabController(
      length: 2,
      // Une réponse attend : on ouvre directement l'historique.
      initialIndex: replies > 0 ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: Text('messages.title'.tr()),
          bottom: TabBar(
            tabs: [
              Tab(text: 'messages.tab_send'.tr()),
              Tab(
                child: Badge(
                  isLabelVisible: replies > 0,
                  label: Text('$replies'),
                  offset: const Offset(14, -6),
                  child: Text('messages.tab_history'.tr()),
                ),
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _ComposeTab(
              childKey: childKey,
              childName: childName,
              childLanguage: childLanguage,
            ),
            _HistoryTab(childKey: childKey, childName: childName),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- envoi

class _ComposeTab extends ConsumerStatefulWidget {
  const _ComposeTab({
    required this.childKey,
    required this.childName,
    required this.childLanguage,
  });

  final ChildKey childKey;
  final String childName;
  final String childLanguage;

  @override
  ConsumerState<_ComposeTab> createState() => _ComposeTabState();
}

class _ComposeTabState extends ConsumerState<_ComposeTab>
    with AutomaticKeepAliveClientMixin {
  final _fr = TextEditingController();
  final _ar = TextEditingController();
  List<Pictogram> _pictos = const [];

  /// Le parent a écrit lui-même la phrase : on ne la remplace plus.
  bool _edited = false;

  /// Mot enregistré pour ce message (`data:audio/...`), ou vide.
  String _voice = '';
  bool _sending = false;

  /// Le message en cours reste là quand le parent regarde l'historique.
  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _fr.dispose();
    _ar.dispose();
    super.dispose();
  }

  List<Pictogram> get _own =>
      ref.read(childPictogramsProvider(widget.childKey)).value ??
      const <Pictogram>[];

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _useQuick(QuickMessage quick) {
    final own = {for (final p in _own) p.id: p};
    setState(() {
      // La version de l'enfant d'abord : elle peut avoir la voix du parent.
      _pictos = [for (final p in quick.pictograms) own[p.id] ?? p];
      _fr.text = quick.textFr;
      _ar.text = quick.textAr;
      _edited = false;
      _voice = '';
    });
  }

  void _setPictos(List<Pictogram> pictos) {
    setState(() {
      _pictos = pictos;
      if (!_edited) {
        _fr.text = sentenceText(pictos, 'fr');
        _ar.text = sentenceText(pictos, 'ar');
      }
      if (pictos.isEmpty) _voice = '';
    });
  }

  Future<void> _add() async {
    final picked = await showPictogramPicker(
      context,
      title: 'messages.add_picto'.tr(),
      first: const ['personnes', 'besoins', 'routine', messageCategory],
      pictograms: [...withSentenceWords(_own), ...messageWords],
      // Une nouvelle image s'ajoute dans « Pictogrammes ».
      allowNew: false,
    );
    if (picked == null || !mounted) return;
    if (_pictos.length >= VisualMessage.maxPictos) return;
    _setPictos([..._pictos, picked]);
  }

  Future<void> _record() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (context) => VoiceRecorderSheet(
        image: _pictos.first.image,
        label: widget.childLanguage == 'ar' ? _ar.text : _fr.text,
        currentAudio: _voice,
        maxDuration: const Duration(seconds: 10),
        onSave: (audio, mimeType) async {
          if (audio.length > SizeLimits.voiceBytes) {
            throw ArgumentError('Voix trop lourde : ${audio.length} octets.');
          }
          if (!mounted) return;
          setState(
            () => _voice = 'data:$mimeType;base64,${base64Encode(audio)}',
          );
        },
        onRemove: () async {
          if (mounted) setState(() => _voice = '');
        },
      ),
    );
  }

  Future<void> _send() async {
    final repository = ref.read(
      messageRepositoryProvider(widget.childKey.parentId),
    );
    final author = ref.read(noteAuthorProvider);
    if (repository == null || author == null || _pictos.isEmpty) return;
    setState(() => _sending = true);
    try {
      await repository.send(
        childId: widget.childKey.childId,
        author: author,
        pictograms: _pictos,
        textFr: _fr.text,
        textAr: _ar.text,
        voice: _voice,
      );
      if (!mounted) return;
      final online = ref.read(connectivityProvider).value ?? true;
      _message(
        online
            ? 'messages.sent'.tr(args: [widget.childName])
            : 'messages.sent_offline'.tr(),
      );
      setState(() {
        _pictos = const [];
        _fr.clear();
        _ar.clear();
        _edited = false;
        _voice = '';
      });
    } catch (error) {
      debugPrint('Message non envoyé : $error');
      if (mounted) _message('messages.send_error'.tr());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Écouté ici pour que les pictogrammes soient prêts à l'ouverture du
    // choix (côté thérapeute, rien d'autre ne les charge).
    final own =
        ref.watch(childPictogramsProvider(widget.childKey)).value ??
        const <Pictogram>[];
    final arabic = context.locale.languageCode == 'ar';

    return ParentPage(
      children: [
        Text(
          'messages.quick'.tr(),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: MediaQuery.sizeOf(context).width >= 720 ? 4 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            // Deux lignes de texte, même agrandi.
            mainAxisExtent: 68 + MediaQuery.textScalerOf(context).scale(40),
          ),
          children: [
            for (final quick in quickMessages)
              ParentCard(
                onTap: () => _useQuick(quick),
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final picto in quick.pictograms)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: SizedBox.square(
                              dimension: 40,
                              child: PictogramImage(picto.image),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      arabic ? quick.textAr : quick.textFr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: ParentTheme.body(
                        13.5,
                        weight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          'messages.compose'.tr(),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'messages.compose_hint'.tr(),
          style: ParentTheme.body(14, color: ParentColors.textMuted),
        ),
        const SizedBox(height: 12),
        _PictoSlots(
          pictos: _pictos,
          arabic: arabic,
          onAdd: _add,
          onRemove: (index) => _setPictos([..._pictos]..removeAt(index)),
        ),
        if (_pictos.isNotEmpty) ...[
          const SizedBox(height: 16),
          TextField(
            controller: _fr,
            maxLength: VisualMessage.maxTextLength,
            onChanged: (_) => setState(() => _edited = true),
            decoration: InputDecoration(
              labelText: 'messages.text_fr'.tr(),
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ar,
            maxLength: VisualMessage.maxTextLength,
            textDirection: ui.TextDirection.rtl,
            onChanged: (_) => setState(() => _edited = true),
            decoration: InputDecoration(
              labelText: 'messages.text_ar'.tr(),
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: _record,
              icon: Icon(
                _voice.isEmpty
                    ? Icons.mic_none_rounded
                    : Icons.check_circle_outline,
              ),
              label: Text(
                _voice.isEmpty
                    ? 'messages.record'.tr()
                    : 'messages.recorded'.tr(),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'messages.preview'.tr(args: [widget.childName]),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          ParentCard(
            padding: const EdgeInsets.all(20),
            child: MessageContent(
              pictos: [for (final p in _pictos) MessagePicto.of(p)],
              own: [...own, ..._pictos],
              text: widget.childLanguage == 'ar' ? _ar.text : _fr.text,
              language: widget.childLanguage,
              pictoSize: 112,
              textStyle: ParentTheme.display(20),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _sending ? null : _send,
            icon: const Icon(Icons.send_rounded),
            label: Text('messages.send'.tr(args: [widget.childName])),
          ),
        ],
      ],
    );
  }
}

/// Les pictogrammes choisis (un appui les retire) et la case « + ».
class _PictoSlots extends StatelessWidget {
  const _PictoSlots({
    required this.pictos,
    required this.arabic,
    required this.onAdd,
    required this.onRemove,
  });

  final List<Pictogram> pictos;
  final bool arabic;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final (index, picto) in pictos.indexed)
          Semantics(
            button: true,
            label: 'messages.remove_picto'.tr(
              args: [arabic ? picto.labelAr : picto.labelFr],
            ),
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: 84,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ParentCard(
                      padding: const EdgeInsets.all(8),
                      onTap: () => onRemove(index),
                      child: PictogramImage(picto.image),
                    ),
                  ),
                  const PositionedDirectional(
                    end: 4,
                    top: 4,
                    child: IgnorePointer(
                      child: Icon(
                        Icons.cancel,
                        size: 20,
                        color: ParentColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (pictos.length < VisualMessage.maxPictos)
          Tooltip(
            message: 'messages.add_picto'.tr(),
            child: SizedBox.square(
              dimension: 84,
              child: ParentCard(
                onTap: onAdd,
                padding: EdgeInsets.zero,
                child: const Center(
                  child: Icon(Icons.add, size: 32, color: ParentColors.ink),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ historique

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab({required this.childKey, required this.childName});

  final ChildKey childKey;
  final String childName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(childMessagesProvider(childKey));
    final author = ref.watch(noteAuthorProvider);
    final isParent = author != null && author.role == noteRoleParent;
    final own =
        ref.watch(childPictogramsProvider(childKey)).value ??
        const <Pictogram>[];
    final repository = ref.watch(messageRepositoryProvider(childKey.parentId));

    // Les réponses affichées sont vues (le thérapeute ne modifie rien).
    final fresh = (messages.value ?? const <VisualMessage>[])
        .where((message) => message.hasNewReply)
        .toList();
    if (isParent && fresh.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => repository?.markRepliesSeen(childKey.childId, fresh),
      );
    }

    return messages.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => LoadErrorView(
        error: error,
        messageKey: 'messages.load_error',
        onRetry: () => ref.invalidate(childMessagesProvider(childKey)),
      ),
      data: (list) {
        if (list.isEmpty) {
          return EmptyState(
            message: 'messages.empty'.tr(args: [childName]),
            icon: Icons.mark_email_unread_outlined,
          );
        }
        return ParentPage(
          children: [
            for (final message in list) ...[
              _HistoryCard(
                message: message,
                own: own,
                onDelete: isParent || message.authorId == author?.uid
                    ? () => repository?.delete(childKey.childId, message.id)
                    : null,
              ),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({
    required this.message,
    required this.own,
    required this.onDelete,
  });

  final VisualMessage message;
  final List<Pictogram> own;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = context.locale.toString();
    final language = context.locale.languageCode;
    final date = DateFormat.MMMEd(locale).add_Hm();
    final reply = message.reply;
    final repliedAt = message.repliedAt;
    final readAt = message.readAt;

    return ParentCard(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    date.format(message.sentAt),
                    if (message.authorName.isNotEmpty) message.authorName,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (message.voice.isNotEmpty)
                IconButton(
                  tooltip: 'messages.listen'.tr(),
                  icon: const Icon(Icons.volume_up_outlined),
                  onPressed: () =>
                      ref.read(voicePlayerProvider).play(message.voice),
                ),
              if (onDelete != null)
                IconButton(
                  tooltip: 'common.delete'.tr(),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onDelete,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final item in resolvePictos(message.pictos, own))
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: SizedBox.square(
                    dimension: 40,
                    child: item.image.isEmpty
                        ? const Icon(Icons.image_outlined)
                        : PictogramImage(item.image),
                  ),
                ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  message.text(language),
                  style: ParentTheme.body(15, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!message.read)
                ParentChip(
                  icon: Icons.schedule_rounded,
                  label: 'messages.status_sent'.tr(),
                  background: ParentColors.amberSoft,
                  foreground: ParentColors.amber,
                )
              else
                ParentChip(
                  icon: Icons.done_all_rounded,
                  label: readAt == null
                      ? 'messages.status_read'.tr()
                      : 'messages.status_read_at'.tr(
                          args: [date.format(readAt)],
                        ),
                ),
              if (reply != null)
                ParentChip(
                  icon: Icons.reply_rounded,
                  label: [
                    replyLabel(reply),
                    if (repliedAt != null)
                      DateFormat.Hm(locale).format(repliedAt),
                  ].join(' · '),
                  background: ParentColors.greenSoft,
                  foreground: ParentColors.green,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
