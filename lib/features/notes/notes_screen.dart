import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/widgets/offline_banner.dart';
import '../../core/widgets/soft_dialog.dart';
import '../../data/models/note.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../parent/auth_service.dart';

/// Longueur maximale d'une note (la même que dans les règles Firestore).
const int noteMaxLength = 2000;

/// Écran « Notes » de la fiche enfant, côté parent et thérapeute : le fil
/// des notes de séance (la plus récente en haut), chacune suivie de ses
/// réponses, avec le nom et le rôle de l'auteur et la date.
///
/// Ouvrir l'écran marque les notes comme lues (la pastille disparaît).
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({
    super.key,
    required this.childKey,
    required this.childName,
  });

  final ChildKey childKey;
  final String childName;

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  /// Notes plus anciennes que la première page, chargées au défilement.
  final List<Note> _older = [];
  bool _loadingOlder = false;
  bool _noMoreOlder = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scroll.position.extentAfter < 400) _loadOlder();
  }

  /// Charge la page suivante (les [NotesRepository.pageSize] notes d'avant
  /// la plus ancienne affichée).
  Future<void> _loadOlder() async {
    if (_loadingOlder || _noMoreOlder) return;
    final firstPage =
        ref.read(childNotesProvider(widget.childKey)).value ?? const [];
    // Moins d'une page : il n'y a rien de plus ancien.
    if (firstPage.length < NotesRepository.pageSize) return;
    final last = _older.isNotEmpty ? _older.last : firstPage.last;
    final repository = _repository;
    if (repository == null) return;
    setState(() => _loadingOlder = true);
    try {
      final page = await repository.fetchOlder(widget.childKey.childId, last);
      if (!mounted) return;
      setState(() {
        _older.addAll(page);
        _noMoreOlder = page.length < NotesRepository.pageSize;
      });
      unawaited(repository.markRead(widget.childKey.childId, page));
    } catch (error) {
      debugPrint('Notes plus anciennes : $error');
    } finally {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  NotesRepository? get _repository =>
      ref.read(notesRepositoryProvider(widget.childKey.parentId));

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    final repository = _repository;
    if (text.isEmpty || repository == null || _sending) return;
    setState(() => _sending = true);
    try {
      await repository.add(widget.childKey.childId, text);
      _text.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _reply(Note note) async {
    final text = await _askText(
      context,
      title: 'notes.replyTo'.tr(args: [note.authorName]),
    );
    if (text == null) return;
    await _repository?.add(widget.childKey.childId, text, replyTo: note.id);
  }

  Future<void> _edit(Note note) async {
    final text = await _askText(
      context,
      title: 'notes.edit'.tr(),
      initial: note.text,
    );
    if (text == null || text == note.text) return;
    await _repository?.edit(widget.childKey.childId, note, text);
  }

  Future<void> _delete(Note note) async {
    final confirmed = await showSoftDialog(
      context: context,
      title: 'notes.deleteTitle'.tr(),
      message: 'notes.deleteMessage'.tr(),
      confirmLabel: 'notes.delete'.tr(),
      cancelLabel: 'common.cancel'.tr(),
    );
    if (confirmed) await _repository?.delete(widget.childKey.childId, note);
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateProvider).value?.uid ?? '';
    final notes = ref.watch(childNotesProvider(widget.childKey));

    // Les notes affichées sont lues : la pastille disparaît.
    ref.listen(childNotesProvider(widget.childKey), (_, next) {
      final list = next.value;
      if (list != null) {
        unawaited(_repository?.markRead(widget.childKey.childId, list));
      }
    });

    return Scaffold(
      appBar: AppBar(title: Text('notes.title'.tr(args: [widget.childName]))),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: notes.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => LoadErrorView(
                  error: error,
                  messageKey: 'notes.loadError',
                  onRetry: () =>
                      ref.invalidate(childNotesProvider(widget.childKey)),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'notes.empty'.tr(),
                          textAlign: TextAlign.center,
                          style: ParentTheme.body(
                            15,
                            color: ParentColors.textMuted,
                          ),
                        ),
                      ),
                    );
                  }
                  final ids = {for (final note in list) note.id};
                  final threads = groupNoteThreads([
                    ...list,
                    for (final note in _older)
                      if (!ids.contains(note.id)) note,
                  ]);
                  return ListView.separated(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    itemCount: threads.length + (_loadingOlder ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == threads.length) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final thread = threads[index];
                      return _ThreadCard(
                        thread: thread,
                        uid: uid,
                        onReply: () => _reply(thread.note),
                        onEdit: _edit,
                        onDelete: _delete,
                      );
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      maxLength: noteMaxLength,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'notes.hint'.tr(),
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'notes.send'.tr(),
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThreadCard extends StatelessWidget {
  const _ThreadCard({
    required this.thread,
    required this.uid,
    required this.onReply,
    required this.onEdit,
    required this.onDelete,
  });

  final NoteThread thread;
  final String uid;
  final VoidCallback onReply;
  final ValueChanged<Note> onEdit;
  final ValueChanged<Note> onDelete;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _NoteTile(
            note: thread.note,
            mine: thread.note.authorId == uid,
            onEdit: onEdit,
            onDelete: onDelete,
          ),
          for (final reply in thread.replies)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 20, top: 8),
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  border: BorderDirectional(
                    start: BorderSide(color: ParentColors.border, width: 3),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 12),
                  child: _NoteTile(
                    note: reply,
                    mine: reply.authorId == uid,
                    onEdit: onEdit,
                    onDelete: onDelete,
                  ),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: onReply,
              icon: const Icon(Icons.reply, size: 18),
              label: Text('notes.reply'.tr()),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({
    required this.note,
    required this.mine,
    required this.onEdit,
    required this.onDelete,
  });

  final Note note;
  final bool mine;
  final ValueChanged<Note> onEdit;
  final ValueChanged<Note> onDelete;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final date = DateFormat.yMMMd(locale).add_Hm().format(note.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    note.authorName.isEmpty
                        ? 'notes.unknownAuthor'.tr()
                        : note.authorName,
                    style: ParentTheme.body(15, weight: FontWeight.w600),
                  ),
                  ParentChip(
                    label: note.byTherapist
                        ? 'notes.roleTherapist'.tr()
                        : 'notes.roleParent'.tr(),
                    background: note.byTherapist
                        ? ParentColors.purpleSoft
                        : ParentColors.greenSoft,
                    foreground: note.byTherapist
                        ? ParentColors.purple
                        : ParentColors.green,
                  ),
                ],
              ),
            ),
            if (mine)
              PopupMenuButton<String>(
                tooltip: 'notes.actions'.tr(),
                onSelected: (value) =>
                    value == 'edit' ? onEdit(note) : onDelete(note),
                itemBuilder: (context) => [
                  PopupMenuItem(value: 'edit', child: Text('notes.edit'.tr())),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('notes.delete'.tr()),
                  ),
                ],
              )
            else
              const SizedBox(height: 40),
          ],
        ),
        Text(
          note.editedAt == null ? date : '$date · ${'notes.edited'.tr()}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Text(note.text, style: ParentTheme.body(15, height: 1.4)),
        ),
      ],
    );
  }
}

/// Petite fenêtre de saisie d'un texte (réponse ou modification).
/// Renvoie le texte, ou `null` si on annule ou s'il est vide.
Future<String?> _askText(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        minLines: 3,
        maxLines: 8,
        maxLength: noteMaxLength,
        textCapitalization: TextCapitalization.sentences,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          child: Text('notes.save'.tr()),
        ),
      ],
    ),
  );
  controller.dispose();
  return result == null || result.isEmpty ? null : result;
}

/// Ouvre l'écran « Notes » de l'enfant [key] (parent ou thérapeute).
Future<void> openNotes(BuildContext context, ChildKey key, String childName) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ParentSpace(
        child: NotesScreen(childKey: key, childName: childName),
      ),
    ),
  );
}

/// Message quand une liste ne se charge pas : « accès refusé » (règles
/// Firestore) ou message général, et un bouton « Réessayer ».
class LoadErrorView extends StatelessWidget {
  const LoadErrorView({
    super.key,
    required this.error,
    required this.messageKey,
    required this.onRetry,
  });

  final Object error;
  final String messageKey;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    debugPrint('$messageKey : $error');
    final denied =
        error is FirebaseException &&
        (error as FirebaseException).code == 'permission-denied';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              denied ? 'common.accessDenied'.tr() : messageKey.tr(),
              textAlign: TextAlign.center,
              style: ParentTheme.body(15, color: ParentColors.textMuted),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text('therapist.retry'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
