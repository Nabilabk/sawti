import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/tts_service.dart';
import '../../data/models/drawing.dart';
import 'drawing_elements.dart';
import 'drawing_tools.dart';
import 'finish_screen.dart';
import 'guided_drawings.dart';

/// « Dessine avec moi » : un dessin en quelques étapes. L'étape en cours
/// est en pointillés gris, avec un rond numéroté au départ et une flèche ;
/// l'enfant suit au doigt. Quand le tracé passe assez près des points
/// (tolérance large), l'étape est finie et la suivante commence.
/// « Étape suivante » passe sans rien vérifier : pas d'erreur possible.
class GuidedScreen extends ConsumerStatefulWidget {
  const GuidedScreen({super.key, required this.drawing});

  final GuidedDrawing drawing;

  @override
  ConsumerState<GuidedScreen> createState() => _GuidedScreenState();
}

class _GuidedScreenState extends ConsumerState<GuidedScreen> {
  final Stopwatch _clock = Stopwatch()..start();
  late final List<List<Stroke>> _strokes = [
    for (final _ in widget.drawing.steps) <Stroke>[],
  ];

  /// Étapes passées avec « Étape suivante » sans assez de tracé : elles
  /// sont dessinées pleines dans l'image finale.
  final Set<int> _skipped = {};
  int _step = 0;
  bool _saving = false;
  Stroke? _current;

  GuidedDrawing get _drawing => widget.drawing;
  bool get _finished => _step >= _drawing.steps.length;

  List<Stroke> get _allStrokes => [for (final s in _strokes) ...s];

  void _start(Offset local, Size size) {
    if (_finished) return;
    final step = _drawing.steps[_step];
    final stroke = Stroke(color: step.color, width: 0.03)
      ..points.add(Offset(local.dx / size.width, local.dy / size.height));
    setState(() {
      _current = stroke;
      _strokes[_step].add(stroke);
    });
  }

  void _move(Offset local, Size size) {
    final stroke = _current;
    if (stroke == null) return;
    setState(
      () => stroke.points.add(
        Offset(local.dx / size.width, local.dy / size.height),
      ),
    );
  }

  void _end() {
    _current = null;
    if (_finished) return;
    final traced = [for (final s in _strokes[_step]) ...s.points];
    if (stepCoverage(_drawing.steps[_step], traced) >= 0.7) {
      setState(() => _step++);
    }
  }

  void _next() {
    if (_finished) return;
    final traced = [for (final s in _strokes[_step]) ...s.points];
    setState(() {
      if (stepCoverage(_drawing.steps[_step], traced) < 0.7) {
        _skipped.add(_step);
      }
      _step++;
    });
  }

  void _again() {
    final index = _finished ? _drawing.steps.length - 1 : _step;
    setState(() {
      _strokes[index].clear();
      _skipped.remove(index);
      _step = index;
    });
  }

  String _instruction() {
    if (_finished) return 'drawing.guided_done'.tr();
    final name = 'drawing.guided_steps.${_drawing.steps[_step].key}'.tr();
    return 'drawing.guided_say'.tr(args: [name]);
  }

  Future<ui.Image> _render() {
    const side = savedImageSide * 1.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    _GuidedPainter(
      drawing: _drawing,
      strokes: _allStrokes,
      skipped: _skipped,
      step: _step,
      showGuide: false,
    ).paint(canvas, const Size.square(side));
    return recorder.endRecording().toImage(savedImageSide, savedImageSide);
  }

  Future<void> _finish() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      // Les étapes pas encore faites sont dessinées pleines.
      for (var i = _step; i < _drawing.steps.length; i++) {
        _skipped.add(i);
      }
      _step = _drawing.steps.length;
      final image = await _render();
      if (!mounted) return;
      final saved = await openFinish(
        context,
        FinishRequest(
          image: image,
          kind: Drawing.kindGuided,
          page: _drawing.id,
          seconds: _clock.elapsed.inSeconds,
          colorCount: {for (final s in _drawing.steps) s.color}.length,
        ),
      );
      if (saved && mounted) context.go(AppRoutes.drawingGallery);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    final scheme = Theme.of(context).colorScheme;
    final steps = _drawing.steps;
    final instruction = _instruction();
    final hasStrokes = _allStrokes.isNotEmpty || _finished;

    return Scaffold(
      backgroundColor: DrawingColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      RoundToolButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'drawing.back'.tr(),
                        onPressed: () => context.go(AppRoutes.guided),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'drawing.guided.${_drawing.id}'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: DrawingColors.ink,
                          ),
                        ),
                      ),
                      Semantics(
                        label: 'drawing.guided_model'.tr(),
                        child: Container(
                          width: 56,
                          height: 56,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFFF0EBE0),
                              width: 2,
                            ),
                          ),
                          child: CustomPaint(
                            painter: GuidedThumbnailPainter(_drawing),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DoneButton(
                        onPressed: hasStrokes && !_saving ? _finish : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final (i, step) in steps.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: _StepChip(
                            label: 'drawing.guided_steps.${step.key}'.tr(),
                            done: i < _step,
                            current: i == _step,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFB9A3E8),
                            width: 3,
                          ),
                        ),
                        child: const Icon(
                          Icons.pets_rounded,
                          color: DrawingColors.violet,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            14,
                            8,
                            6,
                            8,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: const BorderRadiusDirectional.only(
                              topStart: Radius.circular(20),
                              topEnd: Radius.circular(20),
                              bottomEnd: Radius.circular(20),
                              bottomStart: Radius.circular(6),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  instruction,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'drawing.listen'.tr(),
                                onPressed: () => ref
                                    .read(ttsServiceProvider)
                                    .speak(instruction, language),
                                icon: const Icon(Icons.volume_up_rounded),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final size = constraints.biggest;
                            return Semantics(
                              label: instruction,
                              child: GestureDetector(
                                onPanStart: (d) =>
                                    _start(d.localPosition, size),
                                onPanUpdate: (d) =>
                                    _move(d.localPosition, size),
                                onPanEnd: (_) => _end(),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(24),
                                  child: CustomPaint(
                                    size: size,
                                    painter: _GuidedPainter(
                                      drawing: _drawing,
                                      strokes: _allStrokes,
                                      skipped: _skipped,
                                      step: _step,
                                      showGuide: true,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _again,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 60),
                          textStyle: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        icon: const Icon(Icons.replay_rounded),
                        label: Text('drawing.again'.tr()),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _finished ? null : _next,
                          style: FilledButton.styleFrom(
                            backgroundColor: DrawingColors.violet,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 60),
                            textStyle: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: Text('drawing.next_step'.tr()),
                        ),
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

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.label,
    required this.done,
    required this.current,
  });

  final String label;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = done
        ? (const Color(0xFF81C784), const Color(0xFF1F4D2C))
        : current
        ? (DrawingColors.violet, Colors.white)
        : (DrawingColors.violetPale, DrawingColors.violetDark);
    return Semantics(
      label: label,
      selected: current,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
        ),
        child: ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (done) ...[
                Icon(Icons.check_rounded, size: 18, color: foreground),
                const SizedBox(width: 2),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: foreground,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La feuille : les étapes passées sans tracé (pleines), l'étape en cours
/// en pointillés avec ses départs numérotés et une flèche, puis les traits
/// de l'enfant.
class _GuidedPainter extends CustomPainter {
  _GuidedPainter({
    required this.drawing,
    required this.strokes,
    required this.skipped,
    required this.step,
    required this.showGuide,
  });

  final GuidedDrawing drawing;
  final List<Stroke> strokes;
  final Set<int> skipped;
  final int step;
  final bool showGuide;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    final width = size.shortestSide * 0.03;
    for (final i in skipped) {
      if (i >= drawing.steps.length) continue;
      final s = drawing.steps[i];
      paintGuidePaths(canvas, size, s.paths, color: s.color, width: width);
    }
    final guided = showGuide && step < drawing.steps.length;
    if (guided) {
      paintGuidePaths(
        canvas,
        size,
        drawing.steps[step].paths,
        color: const Color(0xFFC9C2B4),
        width: width * 0.7,
        dotted: true,
      );
    }
    paintElements(canvas, size, strokes);
    if (!guided) return;
    for (final (i, path) in drawing.steps[step].paths.indexed) {
      if (path.length < 2) continue;
      final start = Offset(path[0].dx * size.width, path[0].dy * size.height);
      final next = Offset(path[1].dx * size.width, path[1].dy * size.height);
      final direction = (next - start) / math.max(1, (next - start).distance);
      final r = size.shortestSide * 0.035;
      _arrow(canvas, start + direction * (r * 2.4), direction, r);
      canvas.drawCircle(start, r, Paint()..color = DrawingColors.violet);
      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            color: Colors.white,
            fontSize: r * 1.2,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, start - Offset(text.width / 2, text.height / 2));
    }
  }

  void _arrow(Canvas canvas, Offset at, Offset direction, double r) {
    final normal = Offset(-direction.dy, direction.dx);
    final tip = at + direction * r;
    canvas.drawPath(
      Path()
        ..moveTo((at + normal * r * 0.7).dx, (at + normal * r * 0.7).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo((at - normal * r * 0.7).dx, (at - normal * r * 0.7).dy),
      Paint()
        ..color = DrawingColors.violet
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.35
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_GuidedPainter old) => true;
}
