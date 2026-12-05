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
    final sounds = ref.watch(gameSoundsProvider).value ?? const [];
    final games = [
      for (final game in GameType.menuGames)
        if (game != GameType.sounds ||
            (soundOn && sounds.length >= minGameSounds))
          game,
    ];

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
                  for (final (i, game) in games.indexed)
                    SizedBox(
                      width: width,
                      child: _GameStation(
                        game: game,
                        tint: gameTints[i % gameTints.length],
                        level: store.level(childId, game),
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
    required this.pictureSize,
    required this.onPlay,
  });

  final GameType game;
  final (Color, Color) tint;

  /// Plus haut niveau débloqué.
  final int level;
  final double pictureSize;
  final ValueChanged<int> onPlay;

  @override
  Widget build(BuildContext context) {
    final cover = game.cover;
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
                    child: cover != null
                        ? PictogramImage(cover)
                        : game == GameType.sequence
                        ? const SequenceCover()
                        : game == GameType.words
                        ? const SequenceCover(words: true)
                        : game == GameType.sounds
                        ? const Icon(
                            Icons.hearing_rounded,
                            size: 90,
                            color: Color(0xFF3B7DB8),
                          )
                        : const _SortingCover(),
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
                        const SizedBox(height: 10),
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
