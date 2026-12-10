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
import '../../data/models/pictogram_category.dart';
import '../../data/repositories/category_repository.dart';
import '../parent/category_widgets.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/repositories/sentence_repository.dart';
import '../../data/sentence_words.dart';
import '../../data/seed/base_pictograms.dart';
import '../boards/train_page.dart';
import '../counting/basket_game_screen.dart';
import '../counting/counting.dart';
import '../counting/counting_games.dart';
import '../counting/train_widgets.dart';
import '../settings/settings_provider.dart';
import '../letters/letters_games.dart';
import 'emotions/emotions_game.dart';
import 'game_progress_store.dart';
import 'game_screen.dart';
import 'game_strings.dart';
import 'game_type.dart';
import 'games_menu_screen.dart';
import 'image_word/image_word_game.dart';
import 'memory/memory_game_screen.dart';
import 'mirror/mirror_game_screen.dart';
import 'music/music_screen.dart';
import 'puzzle/puzzle_game.dart';
import 'puzzle/puzzle_game_screen.dart';
import 'seek/seek_find_screen.dart';
import '../../data/seed/scenes.dart';
import 'sequence/sequence_game.dart';
import 'sequence/sequence_game_screen.dart';
import 'sequence/sequence_picker.dart';
import 'sequence/words_game.dart';
import 'sounds/sounds_game.dart';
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

  /// Image choisie (puzzle).
  PuzzleImage? _puzzleImage;

  /// Scène choisie (« Cherche et trouve »).
  SearchScene? _scene;

  /// Plus haut niveau débloqué par l'enfant dans ce jeu.
  late final int _unlocked = ref
      .read(gameProgressStoreProvider)
      .level(ref.read(playingChildIdProvider), widget.game);

  /// Niveau joué : jamais plus que le niveau débloqué. « Cherche et
  /// trouve » le laisse changer avant de choisir la scène.
  late int _level = widget.level.clamp(1, _unlocked);

  /// Séquences choisies (jeu « Remets dans l'ordre ») : `routine` est `null`
  /// pour les activités de tous les jours.
  ({RoutineSequence? routine})? _sequence;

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
      '${widget.game.id}_${_category}_${_sequence?.routine?.id}_${_scene?.id}_${_level}_${_round}_${ref.read(selectedChildProvider)?.language}';

  String get _sequenceKey =>
      '${widget.game.id}_${_category}_${_sequence?.routine?.id}_$_round';

  void _back() => context.go(
    widget.game == GameType.music
        ? AppRoutes.home
        : widget.game.isCounting
        ? AppRoutes.counting
        : widget.game.isLetters
        ? AppRoutes.letters
        : AppRoutes.games,
  );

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
    if (widget.game == GameType.sequence) ref.watch(routinesProvider);
    if (widget.game == GameType.sounds) ref.watch(gameSoundsProvider);
    if (widget.game == GameType.imageWord) ref.watch(categoriesProvider);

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
      data: (strings) =>
          KeyedSubtree(key: ValueKey(_sequenceKey), child: _buildGame(strings)),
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
        // Les mêmes images et catégories que dans « Parler ».
        final all = withSentenceWords(_childPictograms);
        final custom = ref.read(categoriesProvider).value ?? const [];
        final groups = imageWordGroups(all, custom, strings.language);
        final category = _category;
        if (category == null || !groups.containsKey(category)) {
          return _CategoryPicker(
            groups: groups,
            custom: custom,
            onBack: _back,
            onPick: (category) => setState(() => _category = category),
          );
        }
        final childId = ref.read(playingChildIdProvider);
        final store = ref.read(gameProgressStoreProvider);
        final questions = _memoize(
          _roundKey,
          () => buildImageWordQuestions(
            pool: all,
            category: category,
            words: groups[category],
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

      case GameType.findLetter:
        return GameScreen(
          game: widget.game,
          level: _level,
          strings: strings,
          questions: _memoize(
            _roundKey,
            () => buildFindLetterQuestions(
              level: _level,
              profile: ref.read(lettersProfileProvider),
              strings: strings,
              random: _random,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.firstLetter:
        return GameScreen(
          game: widget.game,
          level: _level,
          strings: strings,
          questions: _memoize(
            _roundKey,
            () => buildFirstLetterQuestions(
              level: _level,
              profile: ref.read(lettersProfileProvider),
              pictograms: _childPictograms,
              strings: strings,
              random: _random,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.sounds:
        final sounds = ref.read(gameSoundsProvider);
        if (sounds.isLoading) {
          return Scaffold(
            backgroundColor: trainBackground(context),
            body: const LoadingView(),
          );
        }
        final questions = _memoize(
          _roundKey,
          () => buildSoundQuestions(
            level: _level,
            sounds: sounds.value ?? const [],
            strings: strings,
            random: _random,
          ),
        );
        if (questions.isEmpty || !ref.read(settingsProvider).sonActive) {
          return TrainPage(
            title: widget.game.titleKey.tr(),
            onBack: _back,
            child: EmptyState(message: 'games.sounds.unavailable'.tr()),
          );
        }
        return GameScreen(
          game: widget.game,
          level: _level,
          strings: strings,
          questions: questions,
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.words:
        // Phrases favorites et phrases du parent, puis celles de base.
        final available = withSentenceWords(_childPictograms);
        return SequenceGameScreen(
          game: widget.game,
          level: _level,
          strings: strings,
          rounds: _memoize(
            _roundKey,
            () => buildWordRounds(
              level: _level,
              language: strings.language,
              available: available,
              sentences: ref.read(sentencesProvider).value ?? const [],
              random: _random,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.sequence:
        if (_sequence == null && ref.read(routinesProvider).isLoading) {
          return Scaffold(
            backgroundColor: trainBackground(context),
            body: const LoadingView(),
          );
        }
        // Les routines de l'enfant sont proposées si elles ont assez
        // d'étapes ; sinon, la partie commence tout de suite.
        final pictograms = _childPictograms;
        final routines = [
          for (final routine in ref.read(routinesProvider).value ?? const [])
            ?RoutineSequence.from(routine, pictograms),
        ];
        final choice = _sequence ?? (routines.isEmpty ? (routine: null) : null);
        if (choice == null) {
          return SequencePicker(
            routines: routines,
            onBack: _back,
            onPick: (routine) => setState(() => _sequence = (routine: routine)),
          );
        }
        // La partie commencée ne change plus si les routines arrivent après.
        _sequence = choice;
        return SequenceGameScreen(
          level: _level,
          strings: strings,
          rounds: _memoize(
            _roundKey,
            () => buildSequenceRounds(
              level: _level,
              random: _random,
              routine: choice.routine,
            ),
          ),
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.puzzle:
        final image = _puzzleImage;
        if (image == null) {
          return PuzzlePicker(
            images: puzzleImages(
              child: ref.read(selectedChildProvider),
              pictograms: _childPictograms,
            ),
            language: strings.language,
            onPick: (image) => setState(() => _puzzleImage = image),
            onBack: _back,
          );
        }
        return PuzzleGameScreen(
          level: _level,
          image: image,
          strings: strings,
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.mirror:
        return MirrorGameScreen(
          level: _level,
          // Nouveaux défis à chaque « Rejouer ».
          challenges: _memoize(
            _roundKey,
            () => buildMirrorChallenges(level: _level, random: _random),
          ),
          strings: strings,
          onReplay: _replay,
          onBack: _back,
        );

      case GameType.music:
        // Comme le jeu des sons : rien à faire ici si le son est coupé.
        if (!ref.read(settingsProvider).sonActive) {
          return TrainPage(
            title: widget.game.titleKey.tr(),
            onBack: _back,
            child: EmptyState(message: 'games.music.unavailable'.tr()),
          );
        }
        return MusicScreen(level: _level, strings: strings, onBack: _back);

      case GameType.seekFind:
        final scene = _scene;
        if (scene == null) {
          return ScenePicker(
            level: _level,
            unlocked: _unlocked,
            onLevel: (level) => setState(() => _level = level),
            onPick: (scene) => setState(() => _scene = scene),
            onBack: _back,
          );
        }
        return SeekFindScreen(
          level: _level,
          scene: scene,
          strings: strings,
          targets: _memoize(
            _roundKey,
            () =>
                buildSeekTargets(scene: scene, level: _level, random: _random),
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
  const _CategoryPicker({
    required this.groups,
    required this.custom,
    required this.onPick,
    required this.onBack,
  });

  /// Les catégories de « Parler » et leurs images.
  final Map<String, List<Pictogram>> groups;
  final List<PictogramCategory> custom;
  final ValueChanged<String> onPick;
  final VoidCallback onBack;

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
            for (final (i, category) in groups.keys.indexed)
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
                                // La première image de la catégorie.
                                child: PictogramImage(
                                  groups[category]!.first.image,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                categoryLabel(context, category, custom),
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
