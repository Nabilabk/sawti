import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../games/game_progress_store.dart';
import '../games/game_rules.dart';
import '../games/game_type.dart';
import '../settings/settings_provider.dart';
import 'counting.dart';
import 'discover_screen.dart';
import 'train_widgets.dart';

/// L'espace « J'apprends à compter » : la gare des nombres. La mascotte
/// de l'enfant accueille, puis 4 gares le long d'un rail : « Découvrir »
/// (1 à 20) et 3 jeux à 3 niveaux (« Combien ? », « Montre-moi »,
/// « Remplis le wagon »).
class CountingSpaceScreen extends ConsumerWidget {
  const CountingSpaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    if (child == null) {
      return Scaffold(
        appBar: AppBar(title: Text('games.counting.title'.tr())),
        body: SafeArea(
          child: ref.watch(childrenProvider).isLoading
              ? const LoadingView()
              : EmptyState(message: 'games.no_child'.tr()),
        ),
      );
    }

    final store = ref.watch(gameProgressStoreProvider);
    final childId = ref.watch(playingChildIdProvider);
    final item = ref.watch(countItemProvider);
    final stars = ref.watch(totalStarsProvider);
    final upTo20 =
        ref
            .watch(sharedPreferencesProvider)
            .getBool(DiscoverScreen.unlockKey(childId)) ??
        false;
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 700;

    final stations = <Widget>[
      _Station(
        title: 'games.counting.discover'.tr(),
        subtitle: 'games.counting.station.discover'.tr(),
        tint: TrainColors.violetPale,
        accent: TrainColors.violet,
        icon: SizedBox(
          width: 70,
          child: Locomotive(width: 70, label: const Text('3')),
        ),
        progress: upTo20 ? 1 : 0.5,
        onTap: () => context.go(AppRoutes.countingDiscover),
      ),
      for (final (game, tint, accent) in [
        (GameType.howMany, const Color(0xFFFFF1C9), TrainColors.amber),
        (GameType.showMe, const Color(0xFFDDF3DD), const Color(0xFF3E9A5A)),
        (GameType.basket, const Color(0xFFDCEBFA), const Color(0xFF4A86C5)),
      ])
        _Station(
          title: game.titleKey.tr(),
          subtitle: 'games.counting.station.${game.id}'.tr(),
          tint: tint,
          accent: accent,
          icon: _GameIcon(game: game, item: item, accent: accent),
          level: store.level(childId, game),
          onTap: () => context.go(
            AppRoutes.playCounting(game, store.level(childId, game)),
          ),
          onLevel: (level) => context.go(AppRoutes.playCounting(game, level)),
        ),
    ];

    return Scaffold(
      backgroundColor: theme.brightness == Brightness.dark
          ? theme.scaffoldBackgroundColor
          : const Color(0xFFF6F3FC),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Stack(
              children: [
                const Positioned.fill(child: TrainSky()),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    // En bas : la place des collines.
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _RoundButton(
                              tooltip: MaterialLocalizations.of(context)
                                  .backButtonTooltip,
                              icon: Icons.arrow_back_rounded,
                              onPressed: () => context.go(AppRoutes.home),
                            ),
                            const Spacer(),
                            _StarCount(stars: stars),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const CountingMascot(size: 92),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 20),
                                child: SpeechBubble(
                                  title: 'games.counting.welcome'.tr(
                                    args: [child.firstName],
                                  ),
                                  subtitle: 'games.counting.welcomeHint'.tr(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'games.counting.stationTitle'.tr(),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: TrainColors.violetDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            sliver: SliverToBoxAdapter(
              child: Stack(
                children: [
                  // Le rail qui relie les gares.
                  const PositionedDirectional(
                    start: 10,
                    top: 0,
                    bottom: 0,
                    width: 24,
                    child: CustomPaint(painter: _TrackPainter()),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 44),
                    child: wide
                        ? _StationGrid(children: stations)
                        : Column(
                            children: [
                              for (final station in stations) ...[
                                station,
                                const SizedBox(height: 14),
                              ],
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Deux gares par ligne (tablette). Chaque ligne garde la hauteur d'avant
/// (largeur / 2,6) et grandit quand le texte est agrandi (125 / 150 %),
/// au lieu de déborder comme une grille à hauteur fixe.
class _StationGrid extends StatelessWidget {
  const _StationGrid({required this.children});

  final List<Widget> children;

  static const double _spacing = 14;
  static const double _ratio = 2.6;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = (constraints.maxWidth - _spacing) / 2;
        return Column(
          children: [
            for (var i = 0; i < children.length; i += 2) ...[
              if (i > 0) const SizedBox(height: _spacing),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: cell / _ratio),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: children[i]),
                      const SizedBox(width: _spacing),
                      Expanded(
                        child: i + 1 < children.length
                            ? children[i + 1]
                            : const SizedBox(),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Une gare : son image, son nom, une phrase, et ses niveaux (jeux) ou
/// une barre d'avancement (« Découvrir »).
class _Station extends StatelessWidget {
  const _Station({
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.accent,
    required this.icon,
    required this.onTap,
    this.level,
    this.onLevel,
    this.progress,
  });

  final String title;
  final String subtitle;
  final Color tint;
  final Color accent;
  final Widget icon;
  final VoidCallback onTap;

  /// Plus haut niveau débloqué (jeux).
  final int? level;
  final ValueChanged<int>? onLevel;

  /// Avancement de « Découvrir » (0 à 1).
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = this.level;
    final progress = this.progress;
    return PopOnTap(
      scale: 1.03,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: TrainColors.violet.withValues(alpha: 0.16),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Center(child: icon),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: TrainColors.ink,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFF4E5B66),
                          ),
                        ),
                        const SizedBox(height: 6),
                        if (progress != null)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 10,
                              color: accent,
                              backgroundColor: tint,
                            ),
                          ),
                        if (level != null)
                          Row(
                            children: [
                              for (var l = 1; l <= GameRules.maxLevel; l++)
                                Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 6,
                                  ),
                                  child: _LevelPill(
                                    level: l,
                                    unlocked: l <= level,
                                    color: accent,
                                    onTap: () => onLevel?.call(l),
                                  ),
                                ),
                            ],
                          ),
                      ],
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

/// L'image d'un jeu dans sa gare.
class _GameIcon extends StatelessWidget {
  const _GameIcon({
    required this.game,
    required this.item,
    required this.accent,
  });

  final GameType game;
  final CountItem item;
  final Color accent;

  Widget _badge(String text) => Container(
    width: 30,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w800,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    switch (game) {
      case GameType.showMe:
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(Icons.touch_app_rounded, size: 52, color: accent),
            PositionedDirectional(top: -6, end: -12, child: _badge('5')),
          ],
        );
      case GameType.basket:
        final (wagon, shadow) = TrainColors.wagons[2];
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountObjectView(item: item, size: 24),
                const SizedBox(width: 4),
                CountObjectView(item: item, size: 24),
              ],
            ),
            Container(
              width: 60,
              height: 20,
              decoration: BoxDecoration(
                color: wagon,
                borderRadius: BorderRadius.circular(6),
                boxShadow: [
                  BoxShadow(color: shadow, offset: const Offset(0, 3)),
                ],
              ),
            ),
            const SizedBox(height: 3),
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [_Wheel(), SizedBox(width: 26), _Wheel()],
            ),
          ],
        );
      default:
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CountObjectView(item: item, size: 30),
                CountObjectView(item: item, size: 30),
              ],
            ),
            PositionedDirectional(top: -14, end: -14, child: _badge('?')),
          ],
        );
    }
  }
}

class _Wheel extends StatelessWidget {
  const _Wheel();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: TrainColors.wheel, shape: BoxShape.circle),
    child: SizedBox.square(dimension: 12),
  );
}

class _LevelPill extends StatelessWidget {
  const _LevelPill({
    required this.level,
    required this.unlocked,
    required this.color,
    required this.onTap,
  });

  final int level;
  final bool unlocked;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = unlocked
        ? 'games.level'.tr(namedArgs: {'level': '$level'})
        : 'games.level_locked'.tr(namedArgs: {'level': '$level'});
    return Semantics(
      button: unlocked,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: unlocked ? onTap : null,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: unlocked ? color : const Color(0xFFF1ECE0),
            ),
            child: unlocked
                ? Text(
                    '$level',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : const Icon(
                    Icons.lock_rounded,
                    size: 18,
                    color: Color(0xFF8A8F96),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Un bouton rond blanc (retour).
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: TrainColors.ink,
        minimumSize: const Size(48, 48),
      ),
      icon: Icon(icon),
    );
  }
}

/// Les étoiles gagnées par l'enfant.
class _StarCount extends StatelessWidget {
  const _StarCount({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Twinkle(
            child: Icon(Icons.star_rounded, color: TrainColors.star, size: 24),
          ),
          const SizedBox(width: 4),
          Text(
            '$stars',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: TrainColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Le rail vertical, avec ses traverses.
class _TrackPainter extends CustomPainter {
  const _TrackPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rail = Paint()
      ..color = const Color(0xFFC9B8EF)
      ..strokeWidth = 4;
    final tie = Paint()
      ..color = const Color(0xFFDDD1F6)
      ..strokeWidth = 5;
    for (var y = 12.0; y < size.height; y += 40) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), tie);
    }
    canvas.drawLine(const Offset(5, 0), Offset(5, size.height), rail);
    canvas.drawLine(
      Offset(size.width - 5, 0),
      Offset(size.width - 5, size.height),
      rail,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
