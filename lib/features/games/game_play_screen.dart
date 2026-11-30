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
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/seed/base_pictograms.dart';
import '../boards/train_page.dart';
import '../counting/basket_game_screen.dart';
import '../counting/counting.dart';
import '../counting/counting_games.dart';
import '../counting/train_widgets.dart';
import 'emotions/emotions_game.dart';
import 'game_progress_store.dart';
import 'game_screen.dart';
import 'game_strings.dart';
import 'game_type.dart';
import 'games_menu_screen.dart';
import 'image_word/image_word_game.dart';
import 'memory/memory_game_screen.dart';
import 'sorting/sorting_game.dart';
import 'sorting/sorting_game_screen.dart';

/// Lance une partie de [game] au [level] demandé. Pour le jeu image–mot,
/// l'enfant choisit d'abord la catégorie.
///
/// Les consignes sont lues dans la langue de l'enfant (son profil), ou
/// dans celle de l'app s'il n'y a pas d'enfant.
class GamePlayScreen extends ConsumerStatefulWidget {
  const GamePlayScreen({super.key, required this.game, required this.level});

  final GameType game;
  final int level;

  @override
  ConsumerState<GamePlayScreen> createState() => _GamePlayScreenState();
}

class _GamePlayScreenState extends ConsumerState<GamePlayScreen> {
  final Random _random = Random();

  /// Change à chaque « Rejouer » : une nouvelle partie est tirée.
  int _round = 0;

  /// Catégorie choisie (jeu image–mot).
  String? _category;

  /// Niveau joué : jamais plus que le niveau débloqué.
  late final int _level = widget.level.clamp(
    1,
    ref
        .read(gameProgressStoreProvider)
        .level(ref.read(playingChildIdProvider), widget.game),
  );

  /// La partie tirée, gardée tant que la clé ne change pas : une mise à
  /// jour des pictogrammes pendant le jeu ne doit pas changer les questions.
  String? _memoKey;
  Object? _memo;

  T _memoize<T>(String key, T Function() build) {
    if (_memoKey != key) {
      _memoKey = key;
      _memo = build();
    }
    return _memo as T;
  }

  String get _roundKey =>
      '${widget.game.id}_${_category}_${_round}_${ref.read(selectedChildProvider)?.language}';

  void _back() =>
      context.go(widget.game.isCounting ? AppRoutes.counting : AppRoutes.games);

  void _replay() => setState(() => _round++);

  /// Les pictogrammes de l'enfant (avec ses photos et les voix du parent),
  /// ou ceux de base s'il n'y en a pas.
  List<Pictogram> get _childPictograms {
    final list = ref.read(pictogramsProvider).value ?? const [];
    return list.isEmpty ? basePictograms : list;
  }

  @override
  Widget build(BuildContext context) {
    final language =
        ref.watch(selectedChildProvider.select((c) => c?.language)) ??
        context.locale.languageCode;
    final strings = ref.watch(gameStringsProvider(language));
    // Garde les pictogrammes de l'enfant à jour pendant la partie.
    ref.watch(pictogramsProvider);

    return strings.when(
      loading: () => Scaffold(
        backgroundColor: trainBackground(context),
        body: const LoadingView(),
      ),
      error: (_, _) => TrainPage(
        title: widget.game.titleKey.tr(),
        onBack: _back,
        child: EmptyState(message: 'games.load_error'.tr()),
      ),
      data: (strings) => KeyedSubtree(
        key: ValueKey('${widget.game.id}_${_category}_$_round'),
        child: _buildGame(strings),
      ),
    );
  }

  Widget _buildGame(GameStrings strings) {
    switch (widget.game) {
      case GameType.emotions:
        return GameScreen(
          game: widget.game,
          level: _level,
          strings: strings,
          questions: _memoize(
            _roundKey,
            () => buildEmotionQuestions(
              level: _level,
              strings: strings,
              random: _random,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.imageWord:
        final category = _category;
        if (category == null) {
          return _CategoryPicker(
            onBack: _back,
            onPick: (category) => setState(() => _category = category),
          );
        }
        final childId = ref.read(playingChildIdProvider);
        final store = ref.read(gameProgressStoreProvider);
        final questions = _memoize(
          _roundKey,
          () => buildImageWordQuestions(
            pool: _childPictograms,
            category: category,
            level: _level,
            strings: strings,
            random: _random,
            missed: store.missedWords(childId),
          ),
        );
        if (questions.isEmpty) {
          return TrainPage(
            title: widget.game.titleKey.tr(),
            onBack: _back,
            child: EmptyState(message: 'games.image_word.empty'.tr()),
          );
        }
        return GameScreen(
          game: widget.game,
          level: _level,
          strings: strings,
          questions: questions,
          onReplay: _replay,
          onBack: _back,
          onWordResults: (missed, found) =>
              store.saveWordResults(childId, missed: missed, found: found),
        );

      case GameType.memory:
        final baseIds = {for (final p in basePictograms) p.id};
        final pool = _childPictograms
            .where((p) => baseIds.contains(p.id))
            .toList();
        return MemoryGameScreen(
          level: _level,
          strings: strings,
          cards: _memoize(
            _roundKey,
            () => buildMemoryCards(
              pool: pool.length >= 4 ? pool : basePictograms,
              level: _level,
              random: _random,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.howMany:
      case GameType.showMe:
        final profile = ref.read(countingProfileProvider);
        final item = ref.read(countItemProvider);
        final build = widget.game == GameType.howMany
            ? buildHowManyQuestions
            : buildShowMeQuestions;
        return GameScreen(
          game: widget.game,
          level: _level,
          strings: strings,
          questions: _memoize(
            _roundKey,
            () => build(
              level: _level,
              item: item,
              profile: profile,
              strings: strings,
              random: _random,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.basket:
        return BasketGameScreen(
          level: _level,
          strings: strings,
          targets: _memoize(
            _roundKey,
            () => BasketGameScreen.drawTargets(
              level: _level,
              random: _random,
              rework: ref.read(countingProfileProvider).toRework,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.sorting:
        return SortingGameScreen(
          level: _level,
          strings: strings,
          round: _memoize(
            _roundKey,
            () => buildSortingRound(level: _level, random: _random),
          ),
          onReplay: _replay,
          onBack: _back,
        );
    }
  }
}

/// Choix de la catégorie avant une partie du jeu image–mot.
class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({required this.onPick, required this.onBack});

  final ValueChanged<String> onPick;
  final VoidCallback onBack;

  /// Image qui représente chaque catégorie.
  static const Map<String, String> _images = {
    'besoins': 'assets/pictograms/manger.webp',
    'personnes': 'assets/pictograms/maman.webp',
    'lieux': 'assets/pictograms/maison.webp',
    'routine': 'assets/pictograms/se_brosser_les_dents.webp',
  };

  @override
  Widget build(BuildContext context) {
    return TrainPage(
      title: GameType.imageWord.titleKey.tr(),
      bubble: 'games.image_word.choose_category'.tr(),
      onBack: onBack,
      child: LayoutBuilder(
        builder: (context, constraints) => GridView.count(
          // Tout en bas : la place du nuage du coin calme.
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          crossAxisCount: constraints.maxWidth >= 700 ? 4 : 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.9,
          children: [
            for (final (i, category) in imageWordCategories.indexed)
              PopOnTap(
                scale: 1.03,
                child: DecoratedBox(
                  decoration: trainCard(),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(26),
                      onTap: () => onPick(category),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: gameTints[i % gameTints.length].$1,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: PictogramImage(_images[category]!),
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'communication.categories.$category'.tr(),
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(
                                      color: TrainColors.ink,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
