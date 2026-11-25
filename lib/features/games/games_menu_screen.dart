import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/repositories/child_repository.dart';
import 'emotions/emotions_game.dart';
import 'game_progress_store.dart';
import 'game_rules.dart';
import 'game_type.dart';
import 'sorting/sorting_game.dart';

/// Choix du jeu : une grande image par jeu et le niveau atteint par
/// l'enfant. Toucher la carte lance le niveau atteint ; les petits boutons
/// permettent de rejouer un niveau déjà débloqué.
class GamesMenuScreen extends ConsumerStatefulWidget {
  const GamesMenuScreen({super.key});

  @override
  ConsumerState<GamesMenuScreen> createState() => _GamesMenuScreenState();
}

class _GamesMenuScreenState extends ConsumerState<GamesMenuScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Images des jeux (dont celles en ligne du jeu des émotions) mises en
    // cache tout de suite : elles resteront visibles sans Internet.
    precachePictograms(context, [
      for (final game in GameType.menuGames) ?game.cover,
      ...emotionNetworkImages,
    ]);
  }

  void _play(GameType game, int level) {
    context.go(AppRoutes.playGame(game, level));
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(gameProgressStoreProvider);
    final childId = ref.watch(playingChildIdProvider);
    final children = ref.watch(childrenProvider);

    // Pas encore de profil enfant : comme « Communiquer » et « Ma
    // journée », on invite l'enfant à demander à un parent.
    if (ref.watch(selectedChildProvider) == null) {
      return Scaffold(
        appBar: AppBar(title: Text('games.title'.tr())),
        body: SafeArea(
          child: children.isLoading
              ? const LoadingView()
              : EmptyState(
                  message: 'games.no_child'.tr(),
                  image: 'assets/pictograms/jouer.png',
                ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('games.title'.tr())),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 4
                : constraints.maxWidth >= 500
                ? 2
                : 1;
            return GridView.count(
              padding: const EdgeInsets.all(24),
              crossAxisCount: columns,
              mainAxisSpacing: 24,
              crossAxisSpacing: 24,
              childAspectRatio: columns == 1 ? 1.25 : 0.85,
              children: [
                for (final game in GameType.menuGames)
                  GameMenuCard(
                    game: game,
                    level: store.level(childId, game),
                    onPlay: (level) => _play(game, level),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Carte d'un jeu : sa grande image, son nom et les boutons de niveau.
/// Aussi utilisée par l'espace « Compter ».
class GameMenuCard extends StatelessWidget {
  const GameMenuCard({
    super.key,
    required this.game,
    required this.level,
    required this.onPlay,
    this.coverWidget,
  });

  final GameType game;

  /// Dessin à la place de l'image du jeu.
  final Widget? coverWidget;

  /// Plus haut niveau débloqué.
  final int level;
  final ValueChanged<int> onPlay;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final cover = game.cover;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onPlay(level),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                  ),
                  child:
                      coverWidget ??
                      (cover != null
                          ? PictogramImage(cover)
                          : const _SortingCover()),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                game.titleKey.tr(),
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var l = 1; l <= GameRules.maxLevel; l++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _LevelButton(
                        level: l,
                        unlocked: l <= level,
                        current: l == level,
                        onTap: () => onPlay(l),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LevelButton extends StatelessWidget {
  const _LevelButton({
    required this.level,
    required this.unlocked,
    required this.current,
    required this.onTap,
  });

  final int level;
  final bool unlocked;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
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
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: current
                  ? primary
                  : unlocked
                  ? primary.withValues(alpha: 0.2)
                  : AppTheme.text.withValues(alpha: 0.08),
            ),
            child: unlocked
                ? Text(
                    '$level',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: current ? Colors.white : AppTheme.text,
                    ),
                  )
                : Icon(
                    Icons.lock_rounded,
                    size: 20,
                    color: AppTheme.text.withValues(alpha: 0.4),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Image du jeu de tri : trois formes de couleur.
class _SortingCover extends StatelessWidget {
  const _SortingCover();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SortShapeView(
            shape: SortShape.rond,
            color: SortColor.rouge.color,
            size: 70,
          ),
          const SizedBox(width: 8),
          SortShapeView(
            shape: SortShape.triangle,
            color: SortColor.bleu.color,
            size: 70,
          ),
          const SizedBox(width: 8),
          SortShapeView(
            shape: SortShape.etoile,
            color: SortColor.jaune.color,
            size: 70,
          ),
        ],
      ),
    );
  }
}
