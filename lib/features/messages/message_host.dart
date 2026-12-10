import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/current_path.dart';
import '../../core/pictogram_image.dart';
import '../../core/time_of_day.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/visual_message.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../settings/settings_provider.dart';
import 'message_view.dart';

/// Montre les messages du parent à l'enfant, en grand par-dessus l'écran
/// en cours, dès qu'ils arrivent.
///
/// Jamais dans l'espace parent, ni pendant le coin calme ou la question de
/// l'humeur : le message attend que l'enfant en sorte.
class MessageHost extends ConsumerStatefulWidget {
  const MessageHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  /// Chemins où un message n'interrompt pas.
  static const List<String> _quietPrefixes = [
    '/parent',
    '/calm',
    '/mood',
    '/onboarding',
    '/about',
    '/who',
  ];

  static bool canShowAt(String path) => !_quietPrefixes.any(path.startsWith);

  @override
  ConsumerState<MessageHost> createState() => _MessageHostState();
}

class _MessageHostState extends ConsumerState<MessageHost> {
  /// Le message à l'écran. Gardé ici : il n'est plus « non lu » dès qu'il
  /// est montré.
  VisualMessage? _current;

  /// Messages déjà montrés pendant cette session (la base peut mettre un
  /// moment à le savoir).
  final Set<String> _shown = {};

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_onRoute);
    // Arrivé pendant que la tablette était en veille : montré au réveil.
    _lifecycle = AppLifecycleListener(onResume: _next);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_onRoute);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Au démarrage, avant le premier écran, le message attend aussi.
  bool get _quiet {
    final path = widget.router.currentPath;
    return path == null || !MessageHost.canShowAt(path);
  }

  bool get _awake {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  void _onRoute() {
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Entre dans le coin calme ou l'espace parent, ou en sort : le
      // message se cache ou revient.
      setState(() {});
      _next();
    });
  }

  /// Montre le plus ancien message pas encore vu, s'il y en a un.
  void _next() {
    if (!mounted || _current != null || _quiet || !_awake) return;
    final key = ref.read(selectedChildKeyProvider);
    if (key == null) return;
    final now = DateTime.now();
    final message = (ref.read(unreadMessagesProvider).value ?? const [])
        .where((m) => m.isFresh(now) && !_shown.contains(m.id))
        .firstOrNull;
    if (message == null) return;
    _shown.add(message.id);
    setState(() => _current = message);
    unawaited(
      ref
          .read(messageRepositoryProvider(key.parentId))
          ?.markRead(key.childId, message.id),
    );
  }

  void _close() {
    if (!mounted) return;
    setState(() => _current = null);
    // Un autre message attendait peut-être.
    WidgetsBinding.instance.addPostFrameCallback((_) => _next());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(unreadMessagesProvider, (_, _) => _next());
    // Un autre enfant : le message n'était pas pour lui.
    ref.listen(selectedChildKeyProvider, (before, after) {
      if (before != null && before != after && _current != null) {
        setState(() => _current = null);
      }
    });
    final message = _quiet ? null : _current;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Le lecteur d'écran et le clavier restent sur le message.
        ExcludeFocus(
          excluding: message != null,
          child: ExcludeSemantics(
            excluding: message != null,
            child: widget.child,
          ),
        ),
        if (message != null)
          _MessageOverlay(
            key: ValueKey(message.id),
            message: message,
            onClose: _close,
          ),
      ],
    );
  }
}

class _MessageOverlay extends ConsumerStatefulWidget {
  const _MessageOverlay({
    super.key,
    required this.message,
    required this.onClose,
  });

  final VisualMessage message;
  final VoidCallback onClose;

  @override
  ConsumerState<_MessageOverlay> createState() => _MessageOverlayState();
}

class _MessageOverlayState extends ConsumerState<_MessageOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry;
  late final VoicePlayer _player = ref.read(voicePlayerProvider);

  /// La réponse choisie, montrée un instant avant de fermer.
  MessageReply? _reply;

  /// Change à chaque lecture : une lecture plus ancienne s'arrête.
  int _reading = 0;

  @override
  void initState() {
    super.initState();
    // Entrée douce (instantanée si les animations sont coupées).
    _entry = AnimationController(
      vsync: this,
      duration: ref
          .read(settingsProvider)
          .duration(const Duration(milliseconds: 700)),
    )..forward();
    unawaited(_speak());
  }

  @override
  void dispose() {
    _reading++;
    _entry.dispose();
    super.dispose();
  }

  String get _language => ref.read(selectedChildProvider)?.language ?? 'fr';

  /// Lit le message : le mot enregistré par le parent ; sinon chaque
  /// pictogramme avec sa voix s'il l'a enregistrée pour tous ; sinon la
  /// phrase avec la voix de l'app. Rien si le son est coupé.
  Future<void> _speak() async {
    final token = ++_reading;
    final message = widget.message;
    final language = _language;
    await _player.stop();
    if (token != _reading) return;
    if (message.voice.isNotEmpty && await _player.play(message.voice)) return;
    if (!mounted || token != _reading) return;

    final pictos = resolvePictos(message.pictos, _own);
    if (pictos.isNotEmpty && pictos.every((p) => p.voice.isNotEmpty)) {
      for (final picto in pictos) {
        if (!mounted || token != _reading) return;
        await _player.play(picto.voice);
        await _player.waitUntilDone();
      }
      return;
    }
    if (!mounted) return;
    await ref.read(ttsServiceProvider).speak(message.text(language), language);
  }

  List<Pictogram> get _own =>
      ref.read(pictogramsProvider).value ?? const <Pictogram>[];

  Future<void> _answer(MessageReply reply) async {
    if (_reply != null) return;
    setState(() => _reply = reply);
    _reading++;
    final key = ref.read(selectedChildKeyProvider);
    if (key != null) {
      unawaited(
        ref
            .read(messageRepositoryProvider(key.parentId))
            ?.reply(key.childId, widget.message.id, reply),
      );
    }
    unawaited(ref.read(ttsServiceProvider).speak(replyLabel(reply), _language));
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    if (mounted) widget.onClose();
  }

  void _dismiss() {
    _reading++;
    unawaited(_player.stop());
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final curve = CurvedAnimation(parent: _entry, curve: Curves.easeOut);
    final reply = _reply;

    return FadeTransition(
      opacity: curve,
      child: Material(
        color: theme.scaffoldBackgroundColor,
        child: SafeArea(
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(curve),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: reply == null
                            ? _message(theme, constraints.maxWidth)
                            : _sent(theme, reply),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _message(ThemeData theme, double width) {
    final message = widget.message;
    final language = _language;
    final own = ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
    final wide = width >= 700;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            Icon(
              Icons.mail_rounded,
              size: 34,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message.authorName.isEmpty
                    ? 'messages.for_you'.tr()
                    : 'messages.from'.tr(args: [message.authorName]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text(
              formatMinutes(minutesOf(message.sentAt)),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(width: 4),
            // Sans infobulle : cet écran est au-dessus du navigateur.
            Semantics(
              button: true,
              label: 'messages.close'.tr(),
              child: InkResponse(
                radius: 28,
                onTap: _dismiss,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Icon(Icons.close_rounded, size: 28),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        MessageContent(
          pictos: message.pictos,
          own: own,
          text: message.text(language),
          language: language,
          pictoSize: wide
              ? 170
              : message.pictos.length == 1
              ? 190
              : 136,
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: _speak,
          icon: const Icon(Icons.volume_up_rounded, size: 28),
          label: Text('messages.listen'.tr()),
        ),
        const SizedBox(height: 28),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final reply in MessageReply.values)
              _ReplyButton(
                reply: reply,
                size: wide ? 160 : 140,
                onTap: () => _answer(reply),
              ),
          ],
        ),
      ],
    );
  }

  /// « C'est envoyé » : la réponse choisie, en grand.
  Widget _sent(ThemeData theme, MessageReply reply) {
    return Semantics(
      liveRegion: true,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _ReplyButton(reply: reply, size: 200),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                size: 34,
                color: Color(0xFF3E9A5A),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  'messages.reply_sent'.tr(),
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Un grand pictogramme de réponse.
class _ReplyButton extends StatelessWidget {
  const _ReplyButton({required this.reply, required this.size, this.onTap});

  final MessageReply reply;
  final double size;
  final VoidCallback? onTap;

  static Color _color(MessageReply reply) => switch (reply) {
    MessageReply.yes => const Color(0xFF3E9A5A),
    MessageReply.no => const Color(0xFFC8577E),
    MessageReply.ok => const Color(0xFF4A86C5),
    MessageReply.help => const Color(0xFFD99A00),
  };

  @override
  Widget build(BuildContext context) {
    final label = replyLabel(reply);
    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: _color(reply), width: 4),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: size - 50,
                    child: PictogramImage(reply.image),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF2F3A45),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
