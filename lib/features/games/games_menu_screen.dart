import 'dart:math';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/seed/sequences.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import 'emotions/emotions_game.dart';
import 'game_progress_store.dart';
import 'game_rules.dart';
import 'game_type.dart';
import 'sequence/sequence_cover.dart';
import 'sounds/sounds_game.dart';
import '../settings/settings_provider.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/seed/scenes.dart';
import 'game_recommendation.dart';
import 'music/music_data.dart';
import 'seek/scene_painter.dart';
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
    // Images des jeux (dont celles en ligne : émotions, séquences) mises en
    // cache tout de suite : elles resteront visibles sans Internet.
    precachePictograms(context, [
      for (final game in GameType.menuGames) ?game.cover,
      for (final sound in soundSeeds) sound.image,
      ...emotionNetworkImages,
      ...sequenceNetworkImages,
      // « Cherche et trouve » : les objets restent visibles sans Internet.
      for (final scene in searchScenes)
        for (final object in scene.objects) object.image,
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
    // Le jeu des sons disparaît si le son est coupé (ou s'il manque des
    // sons dans l'app).
    final soundOn = ref.watch(settingsProvider.select((s) => s.sonActive));
    // Le miroir a besoin de la caméra : il disparaît si le parent l'a
    // coupée.
    final cameraOn = ref.watch(settingsProvider.select((s) => s.cameraMiroir));
    final sounds = ref.watch(gameSoundsProvider).value ?? const [];
    final games = [
      for (final game in GameType.menuGames)
        if ((game != GameType.sounds ||
                (soundOn && sounds.length >= minGameSounds)) &&
            (game != GameType.mirror || cameraOn))
          game,
    ];
    final progress = ref.watch(progressProvider).value ?? const [];
    final stars = starsByGame(progress);
    final recommended = recommendGame(games, progress, DateTime.now());

    // Pas encore de profil enfant : comme « Communiquer » et « Ma
    // journée », on invite l'enfant à demander à un parent.
    if (ref.watch(selectedChildProvider) == null) {
      return TrainPage(
        title: 'games.title'.tr(),
        child: children.isLoading
            ? const LoadingView()
            : EmptyState(
                message: 'games.no_child'.tr(),
                image: 'assets/pictograms/jouer.webp',
              ),
      );
    }

    return TrainPage(
      title: 'games.title'.tr(),
      bubble: 'games.welcome'.tr(),
      bubbleHint: 'games.welcome_hint'.tr(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 16.0;
          final columns = constraints.maxWidth >= 620 ? 2 : 1;
          final width =
              (min(constraints.maxWidth, 1100) - 32 - gap * (columns - 1)) /
              columns;
          return SingleChildScrollView(
            // Tout en bas : la place du nuage du coin calme.
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            child: Center(
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  if (recommended != null)
                    SizedBox(
                      width: min(constraints.maxWidth, 1100) - 32,
                      child: _RecommendedGame(
                        game: recommended,
                        tint:
                            gameTints[games.indexOf(recommended) %
                                gameTints.length],
                        onPlay: () => _play(
                          recommended,
                          store.level(childId, recommended),
                        ),
                      ),
                    ),
                  for (final (i, game) in games.indexed)
                    SizedBox(
                      width: width,
                      child: _GameStation(
                        game: game,
                        tint: gameTints[i % gameTints.length],
                        level: store.level(childId, game),
                        stars: stars[game.id] ?? 0,
                        pictureSize: (width * 0.3).clamp(80.0, 170.0),
                        onPlay: (level) => _play(game, level),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Les couleurs des cartes : (fond de l'image, couleur du niveau).
const List<(Color, Color)> gameTints = [
  (Color(0xFFFFF1C9), TrainColors.amber),
  (Color(0xFFDDF3DD), Color(0xFF3E8E52)),
  (Color(0xFFDCEBFA), Color(0xFF3B7DB8)),
  (Color(0xFFFBE1EA), Color(0xFFC2577F)),
];

/// Un jeu, comme une gare de « Compter » : son image, son nom et les
/// niveaux.
class _GameStation extends StatelessWidget {
  const _GameStation({
    required this.game,
    required this.tint,
    required this.level,
    required this.stars,
    required this.pictureSize,
    required this.onPlay,
  });

  final GameType game;
  final (Color, Color) tint;

  /// Plus haut niveau débloqué.
  final int level;

  /// Étoiles gagnées dans ce jeu.
  final int stars;
  final double pictureSize;
  final ValueChanged<int> onPlay;

  @override
  Widget build(BuildContext context) {
    final (background, accent) = tint;

    return PopOnTap(
      scale: 1.03,
      child: DecoratedBox(
        decoration: trainCard(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: () => onPlay(level),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: pictureSize,
                    height: pictureSize,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: GameCover(game: game),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.titleKey.tr(),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                color: TrainColors.ink,
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                        ),
                        const SizedBox(height: 4),
                        StarCount(stars: stars, color: accent),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var l = 1; l <= GameRules.maxLevel; l++)
                              GameLevelPill(
                                level: l,
                                unlocked: l <= level,
                                color: accent,
                                onTap: () => onPlay(l),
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

/// Un niveau d'un jeu : son numéro, ou un cadenas s'il n'est pas débloqué.
class GameLevelPill extends StatelessWidget {
  const GameLevelPill({
    super.key,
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
            width: 48,
            height: 48,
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

/// La grande image d'un jeu dans le menu.
class GameCover extends StatelessWidget {
  const GameCover({super.key, required this.game});

  final GameType game;

  @override
  Widget build(BuildContext context) {
    final cover = game.cover;
    if (cover != null) return PictogramImage(cover);
    return switch (game) {
      GameType.sequence => const SequenceCover(),
      GameType.words => const SequenceCover(words: true),
      GameType.sounds => const _IconCover(
        Icons.hearing_rounded,
        Color(0xFF3B7DB8),
      ),
      GameType.puzzle => const _PuzzleCover(),
      GameType.mirror => const _IconCover(
        Icons.face_retouching_natural_rounded,
        Color(0xFFC2577F),
      ),
      GameType.music => const _MusicCover(),
      GameType.seekFind => const _SeekCover(),
      _ => const _SortingCover(),
    };
  }
}

class _IconCover extends StatelessWidget {
  const _IconCover(this.icon, this.color);

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      FittedBox(child: Icon(icon, size: 90, color: color));
}

/// Image du puzzle : quatre pièces, la dernière arrive.
class _PuzzleCover extends StatelessWidget {
  const _PuzzleCover();

  @override
  Widget build(BuildContext context) {
    Widget piece(Color color, {double turn = 0}) => Transform.rotate(
      angle: turn,
      child: Container(
        width: 44,
        height: 44,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
    return FittedBox(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              piece(SortColor.rouge.color),
              piece(SortColor.bleu.color),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              piece(SortColor.jaune.color),
              Transform.translate(
                offset: const Offset(10, 8),
                child: piece(SortColor.vert.color, turn: 0.25),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Image du coin musique : un petit xylophone.
class _MusicCover extends StatelessWidget {
  const _MusicCover();

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final (i, note) in XyloNote.values.take(5).indexed)
            Container(
              width: 16,
              height: 80 - i * 8.0,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: note.color,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
        ],
      ),
    );
  }
}

/// Image de « Cherche et trouve » : le parc et une loupe.
class _SeekCover extends StatelessWidget {
  const _SeekCover();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: const CustomPaint(painter: ScenePainter(SceneKind.parc)),
        ),
        const FittedBox(
          child: Icon(Icons.search_rounded, size: 80, color: TrainColors.ink),
        ),
      ],
    );
  }
}

/// Les étoiles gagnées dans un jeu.
class StarCount extends StatelessWidget {
  const StarCount({super.key, required this.stars, required this.color});

  final int stars;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'games.stars_total'.tr(namedArgs: {'count': '$stars'}),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, color: TrainColors.star, size: 26),
            const SizedBox(width: 4),
            Text(
              '$stars',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Le jeu « Recommandé aujourd'hui », mis en avant en haut du menu.
class _RecommendedGame extends StatelessWidget {
  const _RecommendedGame({
    required this.game,
    required this.tint,
    required this.onPlay,
  });

  final GameType game;
  final (Color, Color) tint;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final (background, accent) = tint;
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: 'games.recommended'.tr(),
      child: DecoratedBox(
        decoration: trainCard().copyWith(
          border: Border.all(color: TrainColors.star, width: 4),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Petit écran : le bouton passe sous le nom du jeu.
              final compact = constraints.maxWidth < 520;
              final play = TrainButton(
                label: 'games.play'.tr(),
                icon: Icons.play_arrow_rounded,
                onPressed: onPlay,
              );
              return Row(
                children: [
                  Container(
                    width: compact ? 76 : 96,
                    height: compact ? 76 : 96,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: GameCover(game: game),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: TrainColors.amber,
                              size: 22,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'games.recommended'.tr(),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: TrainColors.amberDark,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          game.titleKey.tr(),
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: TrainColors.ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (compact) ...[const SizedBox(height: 8), play],
                      ],
                    ),
                  ),
                  if (!compact) ...[const SizedBox(width: 10), play],
                ],
              );
            },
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
