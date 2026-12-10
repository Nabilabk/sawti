import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../boards/train_page.dart';
import '../settings/settings_provider.dart';
import 'game_finish.dart';
import 'game_question.dart';
import 'game_rules.dart';
import 'game_strings.dart';
import 'game_type.dart';
import '../counting/train_widgets.dart';
import 'sequence/sequence_game_screen.dart' show fitTiles;
import 'widgets/game_widgets.dart';

/// Écran de partie réutilisable par les jeux à questions (émotions,
/// image–mot) : 10 questions, consigne lue à voix haute, barre de
/// progression douce.
///
/// Bonne réponse : contour vert, la voix dit « Bravo », question suivante.
/// Mauvaise réponse : ni son d'erreur ni rouge ; le choix se grise et
/// l'enfant réessaie. Le score compte les bonnes réponses du premier coup.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({
    super.key,
    required this.game,
    required this.level,
    required this.questions,
    required this.strings,
    required this.onReplay,
    required this.onBack,
    this.onWordResults,
  });

  final GameType game;
  final int level;
  final List<GameQuestion> questions;

  /// Textes dans la langue de l'enfant (consigne et « Bravo »).
  final GameStrings strings;

  final VoidCallback onReplay;
  final VoidCallback onBack;

  /// Appelé en fin de partie avec les réponses ratées au moins une fois et
  /// celles trouvées du premier coup (pour le jeu image–mot).
  final Future<void> Function(Set<String> missed, Set<String> found)?
  onWordResults;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  /// Temps laissé pour entendre « Bravo » avant la question suivante.
  static const Duration _bravoPause = Duration(milliseconds: 1300);

  final Stopwatch _stopwatch = Stopwatch()..start();
  final Set<String> _missed = {};
  final Set<String> _found = {};

  /// Une entrée par question : la bonne réponse, et si elle a été trouvée
  /// du premier coup (statistiques du jeu des émotions).
  final List<(String, bool)> _answers = [];

  int _index = 0;
  int _score = 0;
  bool _firstTry = true;

  /// Choix déjà essayés (grisés) pour la question en cours.
  final Set<String> _tried = {};

  /// Après une erreur : « Essaie encore une fois ! » sous la consigne.
  bool _tryAgain = false;

  /// La dernière félicitation dite (pour ne pas la répéter).
  String? _praise;
  final Random _random = Random();

  /// Bon choix trouvé : contour vert, plus aucun appui possible.
  String? _correct;

  GameResult? _result;
  bool _finishing = false;
  Timer? _nextTimer;

  /// Les cartes de la question en cours, pour que la mascotte montre la
  /// bonne.
  final Map<String, GlobalKey> _choiceKeys = {};

  GameQuestion get _question => widget.questions[_index];

  /// La main de la mascotte touche la bonne carte.
  GuideDemo? _guide() {
    if (_correct != null || _result != null) return null;
    for (final choice in _question.choices) {
      if (!_question.isCorrect(choice.id)) continue;
      final key = _choiceKeys['${_index}_${choice.id}'];
      final rect = key == null ? null : globalRectOf(key);
      if (rect != null) return GuideDemo.tap(rect);
    }
    return null;
  }

  /// Les réponses sont gardées dans les progrès : émotions trouvées ou
  /// ratées, nombres et lettres réussis ou à retravailler.
  bool get _keepsAnswers =>
      widget.game == GameType.emotions ||
      widget.game.isCounting ||
      widget.game.isLetters;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakInstruction());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precachePictograms(context, [
      for (final question in widget.questions) ...[
        ?question.target,
        for (final choice in question.choices) ?choice.image,
      ],
    ]);
  }

  @override
  void dispose() {
    _nextTimer?.cancel();
    super.dispose();
  }

  Future<void> _speakInstruction() async {
    if (!mounted || _result != null) return;
    final sound = _question.targetSound;
    if (sound != null) {
      // La consigne, puis le son à reconnaître.
      final tts = ref.read(ttsServiceProvider);
      await tts.speak(_question.spoken, widget.strings.language);
      await tts.waitUntilDone();
      if (!mounted || _result != null) return;
      await ref.read(voicePlayerProvider).playGameSound(sound);
      return;
    }
    final voice = _question.targetVoice;
    if (voice != null && await ref.read(voicePlayerProvider).play(voice)) {
      return;
    }
    await ref
        .read(ttsServiceProvider)
        .speak(_question.spoken, widget.strings.language);
  }

  void _onChoice(GameChoice choice) {
    if (_correct != null || _tried.contains(choice.id)) return;
    if (_question.isCorrect(choice.id)) {
      unawaited(ref.read(voicePlayerProvider).playSuccess());
      if (_firstTry) {
        _score++;
        _found.add(_question.answerId);
      }
      _answers.add((_question.answerId, _firstTry));
      final praise = widget.strings.praise(_random, previous: _praise);
      setState(() {
        _correct = choice.id;
        _praise = praise;
        _tryAgain = false;
      });
      ref.read(ttsServiceProvider).speak(praise, widget.strings.language);
      _nextTimer = Timer(_bravoPause, _next);
    } else {
      // Pas de son d'erreur, pas de rouge : le choix se grise doucement.
      _missed.add(_question.answerId);
      setState(() {
        _firstTry = false;
        _tried.add(choice.id);
        _tryAgain = true;
      });
      // Doucement, sans son d'erreur : la voix invite à réessayer.
      ref
          .read(ttsServiceProvider)
          .speak(widget.strings.get('try_again'), widget.strings.language);
    }
  }

  void _next() {
    if (!mounted) return;
    if (_index + 1 >= widget.questions.length) {
      _finish();
      return;
    }
    setState(() {
      _index++;
      _firstTry = true;
      _tried.clear();
      _correct = null;
      _tryAgain = false;
    });
    _speakInstruction();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _stopwatch.stop();
    await widget.onWordResults?.call(_missed, _found.difference(_missed));
    final result = await finishGame(
      ref,
      game: widget.game,
      level: widget.level,
      score: _score,
      duration: _stopwatch.elapsed,
      found: [
        if (_keepsAnswers)
          for (final (id, firstTry) in _answers)
            if (firstTry) id,
      ],
      missed: [
        if (_keepsAnswers)
          for (final (id, firstTry) in _answers)
            if (!firstTry) id,
      ],
    );
    if (!mounted) return;
    setState(() => _result = result);
    unawaited(ref.read(voicePlayerProvider).playApplause());
    await showNewStickers(context, result.newStickers);
  }

  Future<void> _pause() async {
    _stopwatch.stop();
    final quit = await showPauseDialog(context);
    if (!mounted) return;
    if (quit) {
      _nextTimer?.cancel();
      await ref.read(voicePlayerProvider).stop();
      widget.onBack();
    } else {
      _stopwatch.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final counting = widget.game.isCounting;
    // Jeux de compter : fond crème du train des nombres (sauf mode sombre).
    final background = !counting
        ? trainBackground(context)
        : Theme.of(context).brightness == Brightness.light
        ? TrainColors.cream
        : null;
    if (result != null) {
      return Scaffold(
        backgroundColor: background,
        body: SafeArea(
          child: GameEndView(
            result: result,
            onReplay: widget.onReplay,
            onBack: widget.onBack,
            celebration: counting ? const TrainArrival() : null,
          ),
        ),
      );
    }

    final question = _question;
    final textTheme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);

    final progress =
        (_index + (_correct == null ? 0 : 1)) / GameRules.questionsPerGame;
    final board = LayoutBuilder(
      builder: (context, constraints) {
        final target = question.target;
        final targetVisual = question.targetVisual;
        final hasTarget = target != null || targetVisual != null;
        final targetSize = !hasTarget
            ? 0.0
            : (constraints.maxHeight * 0.38).clamp(100.0, 240.0);
        // Un dessin (objets à compter) peut prendre plus de
        // largeur qu'une image carrée.
        final targetWidth = targetVisual == null
            ? targetSize
            : (constraints.maxWidth - 48).clamp(targetSize, targetSize * 2);
        final choicesHeight = constraints.maxHeight - targetSize - 32;
        // Les cartes prennent toute la place libre (sur 1, 2 ou 3 lignes),
        // jusqu'à 2,2 fois la taille choisie dans les réglages.
        final square = question.choices.any(
          (c) => c.image != null || c.visual != null,
        );
        final fit = fitTiles(
          count: question.choices.length,
          width: constraints.maxWidth - 48,
          // Un mot écrit : une carte moins haute (60 %).
          height: (choicesHeight - 8) / (square ? 1 : 0.6),
          gap: 16,
          smallest: 72,
          largest: max(150.0, settings.tailleImages.pixels * 2.2),
        );
        final choiceSize = fit.size;

        return Column(
          children: [
            if (hasTarget)
              Container(
                width: targetWidth,
                height: targetSize,
                padding: const EdgeInsets.all(12),
                decoration: trainCard(),
                child: targetVisual != null
                    ? Builder(builder: targetVisual)
                    : PictogramImage(target!),
              ),
            Expanded(
              child: Center(
                child: SizedBox(
                  width: fit.perRow * choiceSize + (fit.perRow - 1) * 16,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final choice in question.choices)
                        KeyedSubtree(
                          key: _choiceKeys.putIfAbsent(
                            '${_index}_${choice.id}',
                            GlobalKey.new,
                          ),
                          child: _ChoiceCard(
                            choice: choice,
                            size: choiceSize,
                            isCorrect: _correct == choice.id,
                            isTried: _tried.contains(choice.id),
                            language: widget.strings.language,
                            onTap: () => _onChoice(choice),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (!counting) {
      return GameStage(
        progress: progress,
        onPause: _pause,
        onListen: _speakInstruction,
        instruction: question.instruction,
        hint: _tryAgain ? widget.strings.get('try_again') : null,
        language: widget.strings.language,
        guide: _guide,
        child: board,
      );
    }
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            GameTopBar(
              progress: progress,
              onPause: _pause,
              onListen: _speakInstruction,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
              child: Text(
                _tryAgain
                    ? '${question.instruction}\n'
                          '${widget.strings.get('try_again')}'
                    : question.instruction,
                textAlign: TextAlign.center,
                textDirection: widget.strings.language == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: textTheme.headlineMedium,
              ),
            ),
            Expanded(child: board),
          ],
        ),
      ),
    );
  }
}

/// Un choix : image ou mot écrit, sur fond blanc. Contour vert s'il est
/// bon ; grisé (et plus touchable) s'il a déjà été essayé.
class _ChoiceCard extends ConsumerWidget {
  const _ChoiceCard({
    required this.choice,
    required this.size,
    required this.isCorrect,
    required this.isTried,
    required this.language,
    required this.onTap,
  });

  final GameChoice choice;
  final double size;
  final bool isCorrect;
  final bool isTried;
  final String language;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final image = choice.image;
    final label = choice.label;
    final visual = choice.visual;
    final square = image != null || visual != null;

    Widget content = visual != null
        ? Builder(builder: visual)
        : image != null
        ? PictogramImage(image)
        : Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label ?? '',
                textAlign: TextAlign.center,
                textDirection: language == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: Theme.of(context).textTheme.headlineLarge
                    ?.copyWith(color: AppTheme.text),
              ),
            ),
          );
    if (isTried) {
      content = ColorFiltered(colorFilter: greyscaleFilter, child: content);
    }

    return Semantics(
      button: true,
      enabled: !isTried,
      label: label,
      child: AnimatedOpacity(
        opacity: isTried ? 0.35 : 1,
        duration: settings.duration(const Duration(milliseconds: 300)),
        child: GestureDetector(
          onTap: isTried ? null : onTap,
          child: AnimatedContainer(
            duration: settings.duration(const Duration(milliseconds: 250)),
            width: size,
            height: square ? size : size * 0.6,
            padding: const EdgeInsets.all(12),
            decoration: trainCard().copyWith(
              border: Border.all(
                color: isCorrect ? Colors.green : Colors.transparent,
                width: 6,
              ),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
