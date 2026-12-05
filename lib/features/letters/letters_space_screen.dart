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
import '../../data/seed/letters.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../games/game_progress_store.dart';
import '../games/game_rules.dart';
import '../games/game_type.dart';
import '../games/games_menu_screen.dart';
import 'letters_games.dart';

/// L'espace « Lettres » : découvrir l'alphabet de l'enfant (français ou
/// arabe, selon sa langue) et deux jeux à 3 niveaux.
class LettersSpaceScreen extends ConsumerStatefulWidget {
  const LettersSpaceScreen({super.key});

  @override
  ConsumerState<LettersSpaceScreen> createState() => _LettersSpaceScreenState();
}

class _LettersSpaceScreenState extends ConsumerState<LettersSpaceScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Les images des mots sont en ligne : mises en cache dès l'ouverture,
    // elles resteront visibles sans Internet.
    precachePictograms(context, [
      for (final seed in lettersOf(context.locale.languageCode)) seed.image,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    final title = 'games.letters.title'.tr();
    if (child == null) {
      return TrainPage(
        title: title,
        child: ref.watch(childrenProvider).isLoading
            ? const LoadingView()
            : EmptyState(message: 'games.no_child'.tr()),
      );
    }

    final store = ref.watch(gameProgressStoreProvider);
    final childId = ref.watch(playingChildIdProvider);
    final letters = lettersOf(child.language);
    final cards = [
      _SpaceCard(
        title: 'games.letters.discover'.tr(),
        subtitle: 'games.letters.station.discover'.tr(
          namedArgs: {'count': '${letters.length}'},
        ),
        tint: TrainColors.violetPale,
        accent: TrainColors.violet,
        picture: LetterGlyph(letters.first.display(child.language)),
        onTap: () => context.go(AppRoutes.lettersDiscover),
      ),
      _SpaceCard(
        title: 'games.letters.trace'.tr(),
        subtitle: 'games.letters.station.trace'.tr(),
        tint: const Color(0xFFFBE1EA),
        accent: const Color(0xFFC2577F),
        picture: const Icon(
          Icons.gesture_rounded,
          size: 56,
          color: Color(0xFFC2577F),
        ),
        onTap: () => context.go(AppRoutes.lettersTrace),
      ),
      for (final (game, tint, accent, picture) in [
        (
          GameType.findLetter,
          const Color(0xFFFFF1C9),
          TrainColors.amber,
          const Icon(Icons.hearing_rounded, size: 52, color: TrainColors.amber),
        ),
        (
          GameType.firstLetter,
          const Color(0xFFDDF3DD),
          const Color(0xFF3E8E52),
          PictogramImage(letters[1].image),
        ),
      ])
        _SpaceCard(
          title: game.titleKey.tr(),
          subtitle: 'games.letters.station.${game.id}'.tr(),
          tint: tint,
          accent: accent,
          picture: picture,
          level: store.level(childId, game),
          onTap: () => context.go(
            AppRoutes.playLetters(game, store.level(childId, game)),
          ),
          onLevel: (level) => context.go(AppRoutes.playLetters(game, level)),
        ),
    ];

    return TrainPage(
      title: title,
      bubble: 'games.letters.welcome'.tr(args: [child.firstName]),
      bubbleHint: 'games.letters.welcome_hint'.tr(),
      onBack: () => context.go(AppRoutes.home),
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
                  for (final card in cards) SizedBox(width: width, child: card),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// « Découvrir » ou un jeu : son image, son nom, une phrase et ses niveaux.
class _SpaceCard extends StatelessWidget {
  const _SpaceCard({
    required this.title,
    required this.subtitle,
    required this.tint,
    required this.accent,
    required this.picture,
    required this.onTap,
    this.level,
    this.onLevel,
  });

  final String title;
  final String subtitle;
  final Color tint;
  final Color accent;
  final Widget picture;
  final VoidCallback onTap;

  /// Plus haut niveau débloqué (jeux).
  final int? level;
  final ValueChanged<int>? onLevel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = this.level;
    return PopOnTap(
      scale: 1.03,
      child: DecoratedBox(
        decoration: trainCard(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 96,
                      height: 96,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: picture,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: TrainColors.ink,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFF4E5B66),
                          ),
                        ),
                        if (level != null) ...[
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
                                  onTap: () => onLevel?.call(l),
                                ),
                            ],
                          ),
                        ],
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
