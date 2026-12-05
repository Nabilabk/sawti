import 'dart:math';
import 'dart:ui';

import '../../data/seed/letter_strokes.dart';

/// Un trait à suivre : son chemin (grille de 100 × 100) et les points de
/// contrôle, dans le sens du tracé. Un point seul ([isDot]) se touche.
class TraceStroke {
  TraceStroke._(this.path, this.points, {required this.isDot});

  final Path path;
  final List<Offset> points;
  final bool isDot;

  /// Distance entre deux points de contrôle (unités de la grille).
  static const double spacing = 9;

  factory TraceStroke.parse(String source) {
    final parts = [
      for (final m in RegExp(r'[MLQCD]|-?\d+(?:\.\d+)?').allMatches(source))
        m[0]!,
    ];
    if (parts.first == 'D') {
      final dot = Offset(double.parse(parts[1]), double.parse(parts[2]));
      return TraceStroke._(
        Path()..addOval(Rect.fromCircle(center: dot, radius: 2)),
        [dot],
        isDot: true,
      );
    }
    final path = Path();
    var i = 0;
    double next() => double.parse(parts[i++]);
    while (i < parts.length) {
      switch (parts[i++]) {
        case 'M':
          path.moveTo(next(), next());
        case 'L':
          path.lineTo(next(), next());
        case 'Q':
          path.quadraticBezierTo(next(), next(), next(), next());
        case 'C':
          path.cubicTo(next(), next(), next(), next(), next(), next());
        default:
          throw FormatException('Trait illisible', source);
      }
    }
    final metric = path.computeMetrics().first;
    final count = max(2, (metric.length / spacing).ceil() + 1);
    return TraceStroke._(path, [
      for (var k = 0; k < count; k++)
        metric.getTangentForOffset(metric.length * k / (count - 1))!.position,
    ], isDot: false);
  }

  /// Longueur du chemin jusqu'au point de contrôle [index].
  double lengthAt(int index) {
    if (isDot) return 0;
    final metric = path.computeMetrics().first;
    return metric.length * index / (points.length - 1);
  }
}

/// Tous les traits d'une lettre ou d'un chiffre.
class TraceGlyph {
  TraceGlyph(this.glyph, this.strokes);

  final String glyph;
  final List<TraceStroke> strokes;

  static final Map<String, TraceGlyph> _cache = {};

  /// Le tracé de [glyph] (« A », « ب », « 7 »), ou `null` s'il n'existe pas.
  static TraceGlyph? of(String glyph) {
    final sources = letterStrokes[glyph];
    if (sources == null) return null;
    return _cache.putIfAbsent(
      glyph,
      () => TraceGlyph(glyph, [for (final s in sources) TraceStroke.parse(s)]),
    );
  }
}

/// Où en est l'enfant : le trait en cours et le prochain point à toucher.
///
/// Tolérance large pour les petits doigts ; il faut passer près des points
/// dans l'ordre (commencer par la fin du trait ne marche pas). Un coin
/// coupé (un point sauté) est accepté.
class TraceProgress {
  TraceProgress(this.glyph);

  final TraceGlyph glyph;

  /// Distance acceptée autour d'un point (unités de la grille).
  static const double tolerance = 13;

  int stroke = 0;
  int point = 0;

  /// Le doigt a commencé au bon endroit et suit le trait en cours.
  bool _following = false;

  bool get done => stroke >= glyph.strokes.length;

  TraceStroke? get current => done ? null : glyph.strokes[stroke];

  /// Le doigt se pose en [at]. Renvoie `true` si quelque chose avance.
  bool down(Offset at) {
    final current = this.current;
    if (current == null) return false;
    final target = current.points[point];
    final previous = point > 0 ? current.points[point - 1] : null;
    _following =
        (at - target).distance <= tolerance * (current.isDot ? 1.3 : 1) ||
        (previous != null && (at - previous).distance <= tolerance);
    if (!_following) return false;
    return move(at, at);
  }

  /// Le doigt glisse de [from] à [to]. Renvoie `true` si un point est
  /// atteint.
  bool move(Offset from, Offset to) {
    if (!_following) return false;
    var advanced = false;
    while (true) {
      final current = this.current;
      if (current == null) return advanced;
      final points = current.points;
      if (_near(from, to, points[point], current.isDot ? 1.3 : 1)) {
        point++;
      } else if (point + 1 < points.length &&
          _near(from, to, points[point + 1], 1)) {
        point += 2;
      } else {
        return advanced;
      }
      advanced = true;
      if (point >= points.length) {
        stroke++;
        point = 0;
        // Trait suivant : il faut relever le doigt et repartir de son début.
        _following = false;
        return true;
      }
    }
  }

  void up() => _following = false;

  void reset() {
    stroke = 0;
    point = 0;
    _following = false;
  }

  static bool _near(Offset from, Offset to, Offset point, double factor) =>
      _distanceToSegment(point, from, to) <= tolerance * factor;

  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final length2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (length2 == 0) return (p - a).distance;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / length2).clamp(
      0.0,
      1.0,
    );
    return (p - (a + ab * t)).distance;
  }
}
