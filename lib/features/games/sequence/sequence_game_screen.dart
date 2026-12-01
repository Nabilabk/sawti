import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/pictogram_image.dart';
import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
import '../../../data/models/pictogram.dart';
import '../../../data/models/sensory_settings.dart';
import '../../boards/train_page.dart';
import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../game_strings.dart';
import '../game_type.dart';
import '../widgets/game_widgets.dart';
import 'sequence_game.dart';

/// « Remets dans l'ordre » : glisser chaque image dans la case 1, 2, 3…
/// Bonne case : l'image s'y fixe doucement. Mauvaise case : elle revient à
/// sa place, sans son ni rouge. Toucher l'image puis la case marche aussi
/// (pour les enfants qui ont du mal à glisser). À la fin, toute la séquence
/// est lue dans l'ordre.
class SequenceGameScreen extends ConsumerStatefulWidget {
  const SequenceGameScreen({
    super.key,
    required this.level,
    required this.rounds,
    required this.strings,
    required this.onReplay,
    required this.onBack,
  });

  final int level;
  final List<SequenceRound> rounds;
  final GameStrings strings;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  @override
  ConsumerState<SequenceGameScreen> createState() => _SequenceGameScreenState();
}

class _SequenceGameScreenState extends ConsumerState<SequenceGameScreen> {
  /// Temps minimum pour regarder chaque étape relue (son coupé compris).
  static const Duration _readPause = Duration(milliseconds: 900);

  /// Une voix figée ne bloque pas la partie.
  static const Duration _maxVoice = Duration(seconds: 8);

  final Stopwatch _stopwatch = Stopwatch()..start();
  int _round = 0;
  int _score = 0;

  /// Images rangées dans les séquences d'avant (barre de progression).
  int _placedBefore = 0;

  /// Étapes déjà fixées dans leur case.
  final Set<int> _placed = {};

  /// Étapes posées au moins une fois dans une mauvaise case.
  final Set<int> _missed = {};

  /// Image touchée, en attente d'une case.
  int? _selected;

  /// Étape en train d'être relue, à la fin de la séquence.
  int? _reading;

  /// Séquence complète : relecture en cours, plus rien ne se touche.
  bool _done = false;
  bool _quit = false;
  GameResult? _result;

  SequenceRound get _current => widget.rounds[_round];
  String get _language => widget.strings.language;

  String get _instruction => widget.strings.get(
    _current.isRoutine ? 'sequence.routine' : 'sequence.instruction',
    {'name': _current.name(_language)},
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakInstruction());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precachePictograms(context, [
      for (final round in widget.rounds)
        for (final step in round.steps) step.image,
    ]);
  }

  void _speakInstruction() {
    if (!mounted || _done) return;
    ref.read(ttsServiceProvider).speak(_instruction, _language);
  }

  void _select(int step) {
    if (_done || _placed.contains(step)) return;
    setState(() => _selected = _selected == step ? null : step);
    ref
        .read(voicePlayerProvider)
        .speakPictogram(_current.steps[step], _language);
  }

  /// Pose l'image [step] dans la case [slot].
  void _drop(int step, int slot) {
    if (_done || _placed.contains(step) || _placed.contains(slot)) return;
    if (step != slot) {
      // Mauvaise place : l'image revient, l'enfant réessaie.
      setState(() {
        _missed.add(step);
        _selected = null;
      });
      return;
    }
    // La dernière image n'a plus qu'une case : elle ne compte pas.
    final last = _placed.length == _current.steps.length - 1;
    if (!last && !_missed.contains(step)) _score++;
    unawaited(ref.read(voicePlayerProvider).playSuccess());
    setState(() {
      _placed.add(step);
      _selected = null;
      _done = last;
    });
    if (last) unawaited(_readAll());
  }

  /// Relit toute la séquence, étape par étape, puis passe à la suivante.
  Future<void> _readAll() async {
    final voice = ref.read(voicePlayerProvider);
    // La petite clochette d'abord.
    await Future<void>.delayed(_readPause);
    for (var i = 0; i < _current.steps.length; i++) {
      if (!mounted || _quit) return;
      setState(() => _reading = i);
      await Future.wait([
        _say(voice, _current.steps[i]).timeout(_maxVoice, onTimeout: () {}),
        Future<void>.delayed(_readPause),
      ]);
    }
    if (!mounted || _quit) return;
    setState(() => _reading = null);
    unawaited(
      ref
          .read(ttsServiceProvider)
          .speak(widget.strings.get('bravo'), _language),
    );
    await Future<void>.delayed(_readPause);
    if (!mounted || _quit) return;
    _next();
  }

  Future<void> _say(VoicePlayer voice, Pictogram step) async {
    await voice.speakPictogram(step, _language);
    await voice.waitUntilDone();
  }

  void _next() {
    if (_round + 1 >= widget.rounds.length) {
      unawaited(_finish());
      return;
    }
    setState(() {
      _placedBefore += _current.steps.length;
      _round++;
      _placed.clear();
      _missed.clear();
      _done = false;
    });
    _speakInstruction();
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    final result = await finishGame(
      ref,
      game: GameType.sequence,
      level: widget.level,
      score: _score,
      total: sequenceTotal(widget.rounds),
      duration: _stopwatch.elapsed,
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
      _quit = true;
      await ref.read(voicePlayerProvider).stop();
      widget.onBack();
    } else {
      _stopwatch.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (result != null) {
      return Scaffold(
        backgroundColor: trainBackground(context),
        body: SafeArea(
          child: GameEndView(
            result: result,
            onReplay: widget.onReplay,
            onBack: widget.onBack,
          ),
        ),
      );
    }

    final total = widget.rounds.fold(0, (sum, r) => sum + r.steps.length);
    return GameStage(
      progress: (_placedBefore + _placed.length) / total,
      onPause: _pause,
      onListen: _speakInstruction,
      instruction: _instruction,
      language: _language,
      // Arabe : la case 1 est à droite.
      child: Directionality(
        textDirection: _language == 'ar'
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: LayoutBuilder(builder: _board),
      ),
    );
  }

  Widget _board(BuildContext context, BoxConstraints constraints) {
    const gap = 12.0;
    const between = 24.0;
    final count = _current.steps.length;
    final fit = fitTiles(
      count: count,
      width: constraints.maxWidth - 32,
      height: (constraints.maxHeight - between - 24) / 2,
      gap: gap,
    );

    Widget tiles(List<Widget> children) => Center(
      child: SizedBox(
        width: fit.perRow * fit.size + (fit.perRow - 1) * gap,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          runSpacing: gap,
          children: children,
        ),
      ),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          tiles([
            for (var slot = 0; slot < count; slot++)
              _Slot(
                key: ValueKey('slot_${_round}_$slot'),
                number: slot + 1,
                size: fit.size,
                step: _placed.contains(slot) ? _current.steps[slot] : null,
                label: widget.strings.get('sequence.place', {
                  'n': '${slot + 1}',
                }),
                language: _language,
                reading: _reading == slot,
                onDrop: (step) => _drop(step, slot),
                onTap: () {
                  final selected = _selected;
                  if (selected != null) _drop(selected, slot);
                },
              ),
          ]),
          const SizedBox(height: between),
          tiles([
            for (final step in _current.tray)
              if (_placed.contains(step))
                // La place reste vide : les autres images ne bougent pas.
                SizedBox.square(dimension: fit.size)
              else
                _TrayPicture(
                  key: ValueKey('tray_${_round}_$step'),
                  step: step,
                  pictogram: _current.steps[step],
                  language: _language,
                  size: fit.size,
                  selected: _selected == step,
                  onTap: () => _select(step),
                ),
          ]),
        ],
      ),
    );
  }
}

/// La plus grande taille de case (et le nombre par ligne) pour montrer
/// [count] cases dans [width] × [height]. Jamais moins de [smallest]
/// (doigts d'enfant) : la page défile alors.
({double size, int perRow}) fitTiles({
  required int count,
  required double width,
  required double height,
  required double gap,
  double smallest = 84,
  double largest = 190,
}) {
  var best = 0.0;
  var bestPerRow = count;
  for (var perRow = 1; perRow <= count; perRow++) {
    final rows = (count / perRow).ceil();
    final size = min(
      (width - gap * (perRow - 1)) / perRow,
      (height - gap * (rows - 1)) / rows,
    );
    // À taille égale, le moins de lignes possible.
    if (size >= best) {
      best = size;
      bestPerRow = perRow;
    }
  }
  final size = best.clamp(smallest, largest).toDouble();
  final fits = ((width + gap) / (size + gap)).floor().clamp(1, count).toInt();
  return (size: size, perRow: best < smallest ? fits : min(bestPerRow, fits));
}

/// Une case numérotée : vide, ou avec son image fixée.
class _Slot extends ConsumerWidget {
  const _Slot({
    super.key,
    required this.number,
    required this.size,
    required this.step,
    required this.label,
    required this.language,
    required this.reading,
    required this.onDrop,
    required this.onTap,
  });

  final int number;
  final double size;
  final Pictogram? step;
  final String label;
  final String language;

  /// L'étape est en train d'être relue : elle grossit, entourée de vert.
  final bool reading;
  final ValueChanged<int> onDrop;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final step = this.step;
    final name = step == null
        ? null
        : language == 'ar'
        ? step.labelAr
        : step.labelFr;

    return Semantics(
      button: step == null,
      label: name == null ? label : '$label : $name',
      child: DragTarget<int>(
        onWillAcceptWithDetails: (_) => step == null,
        onAcceptWithDetails: (details) => onDrop(details.data),
        builder: (context, candidates, _) {
          final hovering = candidates.isNotEmpty;
          return GestureDetector(
            onTap: step == null ? onTap : null,
            child: AnimatedScale(
              scale: reading ? 1.06 : 1,
              duration: settings.duration(const Duration(milliseconds: 250)),
              child: AnimatedContainer(
                duration: settings.duration(const Duration(milliseconds: 250)),
                width: size,
                height: size,
                decoration:
                    trainCard(
                      radius: 22,
                      color: hovering ? TrainColors.violetPale : Colors.white,
                    ).copyWith(
                      border: Border.all(
                        color: reading
                            ? Colors.green
                            : hovering
                            ? TrainColors.violet
                            : TrainColors.violetLight,
                        width: reading || hovering ? 5 : 3,
                      ),
                    ),
                child: step == null
                    ? Center(
                        child: Text(
                          '$number',
                          style: TextStyle(
                            fontSize: size * 0.4,
                            fontWeight: FontWeight.w800,
                            color: TrainColors.violet,
                          ),
                        ),
                      )
                    : _placed(step, settings),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _placed(Pictogram step, SensorySettings settings) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.7, end: 1),
            duration: settings.duration(const Duration(milliseconds: 450)),
            curve: Curves.easeOut,
            builder: (context, value, child) =>
                Transform.scale(scale: value, child: child),
            child: PictogramImage(step.image),
          ),
        ),
        PositionedDirectional(
          top: 3,
          start: 3,
          child: CircleAvatar(
            radius: 13,
            backgroundColor: TrainColors.violet,
            child: Text(
              '$number',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Une image à ranger : se glisse, ou se touche. Lâchée au mauvais endroit,
/// elle revient doucement à sa place.
class _TrayPicture extends ConsumerStatefulWidget {
  const _TrayPicture({
    super.key,
    required this.step,
    required this.pictogram,
    required this.language,
    required this.size,
    required this.selected,
    required this.onTap,
  });

  final int step;
  final Pictogram pictogram;
  final String language;
  final double size;
  final bool selected;
  final VoidCallback onTap;

  @override
  ConsumerState<_TrayPicture> createState() => _TrayPictureState();
}

class _TrayPictureState extends ConsumerState<_TrayPicture>
    with SingleTickerProviderStateMixin {
  late final AnimationController _return = AnimationController(
    vsync: this,
    value: 1,
  );

  /// Où l'image a été lâchée, par rapport à sa place.
  Offset _from = Offset.zero;

  @override
  void initState() {
    super.initState();
    // Créé tout de suite : `dispose` ne doit pas être le premier à le lire.
    _return.value = 1;
  }

  @override
  void dispose() {
    _return.dispose();
    super.dispose();
  }

  void _onDragEnd(DraggableDetails details) {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    _from = details.offset - box.localToGlobal(Offset.zero);
    _return
      ..duration = ref
          .read(settingsProvider)
          .duration(const Duration(milliseconds: 450))
      ..forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: widget.size,
      height: widget.size,
      padding: const EdgeInsets.all(8),
      decoration: trainCard(radius: 22).copyWith(
        border: Border.all(
          color: widget.selected ? TrainColors.violet : Colors.transparent,
          width: 5,
        ),
      ),
      child: PictogramImage(widget.pictogram.image),
    );

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.language == 'ar'
          ? widget.pictogram.labelAr
          : widget.pictogram.labelFr,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _return,
          builder: (context, child) => Transform.translate(
            offset: _from * (1 - Curves.easeInOut.transform(_return.value)),
            child: child,
          ),
          child: Draggable<int>(
            data: widget.step,
            maxSimultaneousDrags: 1,
            onDragEnd: _onDragEnd,
            feedback: Material(color: Colors.transparent, child: card),
            childWhenDragging: Opacity(opacity: 0.25, child: card),
            child: card,
          ),
        ),
      ),
    );
  }
}
