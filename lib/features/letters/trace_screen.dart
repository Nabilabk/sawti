import 'dart:async';
import 'dart:math';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/seed/letter_strokes.dart';
import '../../data/seed/letters.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../games/game_strings.dart';
import 'trace.dart';

/// « J'écris » : la lettre (ou le chiffre) en pointillés gris, des points
/// numérotés montrent où commence chaque trait et dans quel sens. L'enfant
/// trace avec le doigt ; le trait se colore. En arabe, de droite à gauche.
class TraceScreen extends ConsumerStatefulWidget {
  const TraceScreen({super.key});

  @override
  ConsumerState<TraceScreen> createState() => _TraceScreenState();
}

class _TraceScreenState extends ConsumerState<TraceScreen> {
  static const double _tileWidth = 52;

  final ScrollController _strip = ScrollController();
  bool _digits = false;
  int _index = 0;
  late TraceProgress _progress;

  /// Le trait du doigt, pour le dessiner (grille de 100 × 100).
  final List<List<Offset>> _trail = [];
  Offset? _last;
  bool _celebrate = false;

  String get _language =>
      ref.read(selectedChildProvider)?.language ?? context.locale.languageCode;

  List<String> get _glyphs => _digits
      ? traceDigits
      : [for (final seed in lettersOf(_language)) seed.letter];

  String get _glyph => _glyphs[_index];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(_load);
      _sayGlyph();
    });
  }

  @override
  void dispose() {
    _strip.dispose();
    super.dispose();
  }

  bool _loaded = false;

  void _load() {
    _progress = TraceProgress(TraceGlyph.of(_glyph)!);
    _trail.clear();
    _last = null;
    _celebrate = false;
    _loaded = true;
  }

  Future<String> _name() async {
    if (_digits) {
      final strings = await ref.read(gameStringsProvider(_language).future);
      return strings.get('counting.numbers.${int.parse(_glyph)}');
    }
    return lettersOf(_language).firstWhere((l) => l.letter == _glyph).name;
  }

  Future<void> _sayGlyph() async {
    final name = await _name();
    if (!mounted) return;
    unawaited(ref.read(ttsServiceProvider).speak(name, _language));
  }

  void _go(int index) {
    if (index < 0 || index >= _glyphs.length) return;
    setState(() {
      _index = index;
      _load();
    });
    if (_strip.hasClients) {
      final position = _strip.position;
      _strip.jumpTo(
        (index * _tileWidth - position.viewportDimension / 2 + _tileWidth / 2)
            .clamp(0.0, position.maxScrollExtent),
      );
    }
    _sayGlyph();
  }

  void _switchSet(bool digits) {
    if (digits == _digits) return;
    setState(() {
      _digits = digits;
      _index = 0;
      _load();
    });
    if (_strip.hasClients) _strip.jumpTo(0);
    _sayGlyph();
  }

  void _restart() => setState(_load);

  Offset _toGrid(Offset local, double size) => local * (100 / size);

  void _down(Offset local, double size) {
    if (_progress.done) return;
    final at = _toGrid(local, size);
    _last = at;
    _trail.add([at]);
    final before = _progress.stroke;
    _progress.down(at);
    _after(before);
  }

  void _move(Offset local, double size) {
    final last = _last;
    if (last == null || _progress.done) return;
    final at = _toGrid(local, size);
    _trail.last.add(at);
    _last = at;
    final before = _progress.stroke;
    _progress.move(last, at);
    _after(before);
  }

  void _up() {
    _last = null;
    _progress.up();
  }

  void _after(int strokeBefore) {
    setState(() {});
    if (_progress.stroke == strokeBefore) return;
    unawaited(ref.read(voicePlayerProvider).playSuccess());
    if (_progress.done) unawaited(_finished());
  }

  Future<void> _finished() async {
    setState(() => _celebrate = true);
    final strings = await ref.read(gameStringsProvider(_language).future);
    if (!mounted) return;
    unawaited(
      ref.read(ttsServiceProvider).speak(strings.get('bravo'), _language),
    );
  }

  @override
  Widget build(BuildContext context) {
    final language =
        ref.watch(selectedChildProvider.select((c) => c?.language)) ??
        context.locale.languageCode;
    final strings = ref.watch(gameStringsProvider(language));

    return TrainPage(
      title: 'games.letters.trace'.tr(),
      onBack: () => context.go(AppRoutes.letters),
      trailing: [
        TrainRoundButton(
          tooltip: 'games.listen_again'.tr(),
          icon: Icons.volume_up_rounded,
          filled: true,
          onPressed: _sayGlyph,
        ),
      ],
      child: strings.when(
        loading: () => const LoadingView(),
        error: (_, _) => EmptyState(message: 'games.load_error'.tr()),
        data: (strings) => !_loaded
            ? const LoadingView()
            : Directionality(
                textDirection: language == 'ar'
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: _content(strings),
              ),
      ),
    );
  }

  Widget _content(GameStrings strings) {
    final glyphs = _glyphs;
    final pills = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          TrainPill(
            label: strings.get('letters.trace_letters'),
            icon: Icons.abc_rounded,
            selected: !_digits,
            onTap: () => _switchSet(false),
          ),
          const SizedBox(width: 8),
          TrainPill(
            label: strings.get('letters.trace_digits'),
            icon: Icons.onetwothree_rounded,
            selected: _digits,
            onTap: () => _switchSet(true),
          ),
        ],
      ),
    );
    final strip = SizedBox(
      height: 64,
      child: ListView.builder(
        controller: _strip,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        itemExtent: _tileWidth,
        itemCount: glyphs.length,
        itemBuilder: (context, i) => _StripGlyph(
          glyph: glyphs[i],
          selected: i == _index,
          onTap: () => _go(i),
        ),
      ),
    );
    final buttons = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: TrainButton(
              label: strings.get('counting.previous'),
              icon: Icons.arrow_back_rounded,
              filled: false,
              onPressed: _index > 0 ? () => _go(_index - 1) : null,
            ),
          ),
          const SizedBox(width: 10),
          TrainRoundButton(
            tooltip: strings.get('letters.trace_restart'),
            icon: Icons.refresh_rounded,
            onPressed: _restart,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TrainButton(
              label: strings.get('counting.next'),
              icon: Icons.arrow_forward_rounded,
              onPressed: _index + 1 < glyphs.length
                  ? () => _go(_index + 1)
                  : null,
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Téléphone couché : la lettre à gauche, aussi grande que possible,
        // les commandes à droite.
        final wide =
            constraints.maxWidth > constraints.maxHeight * 1.3 &&
            constraints.maxHeight < 520;
        if (wide) {
          final size = max(120.0, constraints.maxHeight - 16);
          return Row(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 0, 8),
                child: _canvas(strings, size),
              ),
              Expanded(
                child: Column(
                  children: [pills, strip, const Spacer(), buttons],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            pills,
            strip,
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => _canvas(
                  strings,
                  max(
                    120.0,
                    min(constraints.maxWidth - 32, constraints.maxHeight - 16),
                  ),
                ),
              ),
            ),
            buttons,
          ],
        );
      },
    );
  }

  /// La grande case où l'enfant trace.
  Widget _canvas(GameStrings strings, double size) {
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: trainCard(
          color: _celebrate ? const Color(0xFFEAF7EE) : Colors.white,
        ),
        child: Semantics(
          label: strings.get('letters.trace_hint'),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanDown: (d) => _down(d.localPosition, size),
            onPanUpdate: (d) => _move(d.localPosition, size),
            onPanEnd: (_) => _up(),
            onPanCancel: _up,
            child: CustomPaint(
              size: Size.square(size),
              painter: TracePainter(progress: _progress, trail: _trail),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dessine la lettre à suivre (grille de 100 × 100 mise à la taille), ce qui est déjà tracé et le doigt.
class TracePainter extends CustomPainter {
  TracePainter({required this.progress, required this.trail});

  final TraceProgress progress;
  final List<List<Offset>> trail;

  static const Color _guide = Color(0xFFC9CDD6);
  static const Color _done = TrainColors.violet;
  static const Color _next = Color(0xFF3E9A5A);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 100;
    canvas.save();
    canvas.scale(scale);

    final guide = Paint()
      ..color = _guide
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final filled = Paint()
      ..color = _done
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final strokes = progress.glyph.strokes;
    for (final (i, stroke) in strokes.indexed) {
      if (stroke.isDot) {
        final reached = i < progress.stroke;
        canvas.drawCircle(
          stroke.points.first,
          5,
          Paint()..color = reached ? _done : _guide,
        );
        continue;
      }
      // Pointillés gris.
      for (final metric in stroke.path.computeMetrics()) {
        for (double d = 0; d < metric.length; d += 9) {
          canvas.drawPath(
            metric.extractPath(d, min(d + 4, metric.length)),
            guide,
          );
        }
      }
      // Ce qui est déjà tracé : en couleur.
      final length = i < progress.stroke
          ? double.infinity
          : i == progress.stroke
          ? stroke.lengthAt(max(0, progress.point - 1))
          : 0.0;
      if (length > 0) {
        for (final metric in stroke.path.computeMetrics()) {
          canvas.drawPath(
            metric.extractPath(0, min(length, metric.length)),
            filled,
          );
        }
      }
    }

    // Le doigt de l'enfant.
    final finger = Paint()
      ..color = _done.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final line in trail) {
      if (line.length < 2) continue;
      canvas.drawPath(Path()..addPolygon(line, false), finger);
    }

    // Le départ de chaque trait, numéroté ; celui à faire est vert, avec
    // une flèche qui montre le sens.
    for (final (i, stroke) in strokes.indexed) {
      if (i < progress.stroke) continue;
      final current = i == progress.stroke;
      final start = current
          ? stroke.points[progress.point]
          : stroke.points.first;
      if (current && !stroke.isDot) {
        _arrow(canvas, stroke, progress.point);
      }
      canvas.drawCircle(
        start,
        current ? 7 : 5.5,
        Paint()..color = current ? _next : const Color(0xFF9AA2AE),
      );
      final number = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: TextStyle(
            fontSize: current ? 9 : 7.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(canvas, start - Offset(number.width / 2, number.height / 2));
    }
    canvas.restore();
  }

  /// Une petite flèche verte un peu après le point de départ.
  void _arrow(Canvas canvas, TraceStroke stroke, int from) {
    final points = stroke.points;
    if (from + 1 >= points.length) return;
    final a = points[from];
    final b = points[min(from + 2, points.length - 1)];
    final direction = b - a;
    if (direction.distance == 0) return;
    final unit = direction / direction.distance;
    final tip = a + unit * 15;
    final side = Offset(-unit.dy, unit.dx);
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(
          (tip - unit * 5 + side * 3.5).dx,
          (tip - unit * 5 + side * 3.5).dy,
        )
        ..lineTo(
          (tip - unit * 5 - side * 3.5).dx,
          (tip - unit * 5 - side * 3.5).dy,
        )
        ..close(),
      Paint()..color = _next,
    );
  }

  @override
  bool shouldRepaint(TracePainter old) => true;
}

/// Une lettre (ou un chiffre) de la bande du haut.
class _StripGlyph extends StatelessWidget {
  const _StripGlyph({
    required this.glyph,
    required this.selected,
    required this.onTap,
  });

  final String glyph;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? TrainColors.violet : Colors.white,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Center(
              child: Text(
                glyph,
                style: TextStyle(
                  fontSize: 24,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : TrainColors.violetDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
