import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/current_path.dart';
import '../../core/reminder_service.dart';
import '../../core/tts_service.dart';
import '../../data/models/badge.dart';
import '../../data/repositories/badge_repository.dart';
import '../../data/repositories/child_repository.dart';
import '../settings/settings_provider.dart';
import 'album_widgets.dart';

/// Fête les badges que l'enfant vient de gagner : une animation douce
/// par-dessus l'écran, puis le badge rejoint « Mon album » et le parent
/// est prévenu.
///
/// Seulement sur les écrans où l'enfant choisit une activité : jamais au
/// milieu d'un jeu, d'une phrase, d'un dessin ou du coin calme.
class BadgeHost extends ConsumerStatefulWidget {
  const BadgeHost({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  static const Set<String> _places = {
    AppRoutes.home,
    AppRoutes.games,
    AppRoutes.counting,
    AppRoutes.letters,
    AppRoutes.stories,
    AppRoutes.boards,
    AppRoutes.drawing,
    AppRoutes.stars,
    AppRoutes.album,
  };

  static bool canShowAt(String path) => _places.contains(path);

  @override
  ConsumerState<BadgeHost> createState() => _BadgeHostState();
}

class _BadgeHostState extends ConsumerState<BadgeHost> {
  /// Les badges à l'écran, vide si rien à fêter.
  List<BadgeProgress> _current = const [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_schedule);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.router.routerDelegate.removeListener(_schedule);
    super.dispose();
  }

  /// Un petit moment après l'arrivée sur l'écran, pour ne pas surprendre.
  void _schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1200), _check);
  }

  void _check() {
    if (!mounted || _current.isNotEmpty) return;
    final path = widget.router.currentPath;
    if (path == null || !BadgeHost.canShowAt(path)) return;
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(badgeRepositoryProvider);
    if (child == null || repository == null) return;
    final celebrated = ref.read(celebratedBadgesProvider(child.id)).value;
    if (celebrated == null) return;
    final List<ChildBadge> saved =
        ref.read(childBadgesProvider).value ?? const [];
    final stored = {for (final badge in saved) badge.id};
    final fresh = [
      for (final progress in ref.read(badgeProgressProvider))
        if (progress.earned &&
            !celebrated.contains(progress.badge.id) &&
            !stored.contains(progress.badge.id))
          progress,
    ];
    if (fresh.isEmpty) return;

    setState(() => _current = fresh);
    unawaited(
      rememberCelebrated(ref, child.id, [for (final p in fresh) p.badge.id]),
    );
    unawaited(repository.unlock(child.id, fresh));
    unawaited(
      ReminderService.instance.showBadges(child, [
        for (final p in fresh) p.badge.name(context.locale.languageCode),
      ]),
    );
  }

  void _close({bool openAlbum = false}) {
    setState(() => _current = const []);
    if (openAlbum) widget.router.go(AppRoutes.album);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(badgeProgressProvider, (_, _) => _schedule());
    final childId = ref.watch(selectedChildProvider.select((c) => c?.id));
    if (childId != null) {
      ref.listen(celebratedBadgesProvider(childId), (_, _) => _schedule());
    }
    // Un autre enfant : ces badges n'étaient pas pour lui.
    ref.listen(selectedChildProvider.select((c) => c?.id), (before, after) {
      if (before != null && before != after && _current.isNotEmpty) {
        setState(() => _current = const []);
      }
    });
    final open = _current.isNotEmpty;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: open,
          child: ExcludeSemantics(excluding: open, child: widget.child),
        ),
        if (open)
          _Celebration(
            key: ValueKey(_current.first.badge.id),
            badges: [for (final p in _current) p.badge],
            onContinue: _close,
            onAlbum: () => _close(openAlbum: true),
          ),
      ],
    );
  }
}

class _Celebration extends ConsumerStatefulWidget {
  const _Celebration({
    super.key,
    required this.badges,
    required this.onContinue,
    required this.onAlbum,
  });

  final List<BadgeSeed> badges;
  final VoidCallback onContinue;
  final VoidCallback onAlbum;

  @override
  ConsumerState<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends ConsumerState<_Celebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entry;
  bool _spoken = false;

  @override
  void initState() {
    super.initState();
    // Douce et lente ; instantanée si les animations sont coupées.
    _entry = AnimationController(
      vsync: this,
      duration: ref
          .read(settingsProvider)
          .duration(const Duration(milliseconds: 1100)),
    )..forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_spoken) return;
    _spoken = true;
    final language = context.locale.languageCode;
    final names = [for (final b in widget.badges) b.name(language)];
    unawaited(
      ref
          .read(ttsServiceProvider)
          .speak('${'album.new_badge'.tr()} ${names.join(', ')}', language),
    );
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final language = context.locale.languageCode;
    final badges = widget.badges;
    final alone = badges.length == 1;

    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _entry,
        curve: const Interval(0, 0.5, curve: Curves.easeOut),
      ),
      child: Material(
        color: theme.scaffoldBackgroundColor,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      alone ? 'album.new_badge'.tr() : 'album.new_badges'.tr(),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                  const SizedBox(height: 28),
                  ScaleTransition(
                    scale: Tween<double>(begin: 0.85, end: 1).animate(
                      CurvedAnimation(parent: _entry, curve: Curves.easeOut),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 20,
                      runSpacing: 20,
                      children: [
                        for (final badge in badges)
                          SizedBox(
                            width: alone ? 260 : 140,
                            child: Column(
                              children: [
                                BadgeMedal(
                                  badge: badge,
                                  size: alone ? 190 : 110,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  badge.name(language),
                                  textAlign: TextAlign.center,
                                  style: alone
                                      ? theme.textTheme.titleLarge
                                      : theme.textTheme.titleSmall,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      FilledButton.icon(
                        onPressed: widget.onContinue,
                        icon: const Icon(Icons.check_rounded, size: 28),
                        label: Text('album.continue'.tr()),
                      ),
                      OutlinedButton.icon(
                        onPressed: widget.onAlbum,
                        icon: const Icon(Icons.photo_album_outlined, size: 28),
                        label: Text('album.title'.tr()),
                      ),
                    ],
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
