import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Une étape de « Dessine avec moi » : son nom (`drawing.guided_steps.<key>`),
/// sa couleur et les chemins à suivre (points en fractions d'une toile
/// carrée, dans le sens du tracé).
class GuidedStep {
  const GuidedStep(this.key, this.color, this.paths);

  final String key;
  final Color color;
  final List<List<Offset>> paths;
}

/// Un dessin à faire pas à pas (`drawing.guided.<id>`).
class GuidedDrawing {
  const GuidedDrawing(this.id, this.steps);

  final String id;
  final List<GuidedStep> steps;
}

List<Offset> _circle(Offset c, double r, {double start = -math.pi / 2}) => [
  for (var i = 0; i <= 36; i++)
    c +
        Offset(
          r * math.cos(start + i * 2 * math.pi / 36),
          r * math.sin(start + i * 2 * math.pi / 36),
        ),
];

List<Offset> _ellipse(Offset c, double rx, double ry) => [
  for (var i = 0; i <= 40; i++)
    c +
        Offset(
          rx * math.cos(math.pi + i * 2 * math.pi / 40),
          ry * math.sin(math.pi + i * 2 * math.pi / 40),
        ),
];

List<Offset> _arc(Offset c, double r, double from, double to) => [
  for (var i = 0; i <= 16; i++)
    c +
        Offset(
          r * math.cos(from + (to - from) * i / 16),
          r * math.sin(from + (to - from) * i / 16),
        ),
];

final List<GuidedDrawing> guidedDrawings = [
  GuidedDrawing('soleil', [
    GuidedStep('rond', const Color(0xFFFFB74D), [
      _circle(const Offset(0.5, 0.5), 0.2),
    ]),
    GuidedStep('rayons', const Color(0xFFFFB74D), [
      for (var i = 0; i < 8; i++)
        [
          Offset(
            0.5 + 0.27 * math.cos(-math.pi / 2 + i * math.pi / 4),
            0.5 + 0.27 * math.sin(-math.pi / 2 + i * math.pi / 4),
          ),
          Offset(
            0.5 + 0.42 * math.cos(-math.pi / 2 + i * math.pi / 4),
            0.5 + 0.42 * math.sin(-math.pi / 2 + i * math.pi / 4),
          ),
        ],
    ]),
    GuidedStep('sourire', const Color(0xFF546E7A), [
      [const Offset(0.43, 0.44), const Offset(0.43, 0.47)],
      [const Offset(0.57, 0.44), const Offset(0.57, 0.47)],
      _arc(const Offset(0.5, 0.5), 0.09, math.pi * 0.2, math.pi * 0.8),
    ]),
  ]),
  GuidedDrawing('maison', [
    GuidedStep('murs', const Color(0xFF64B5F6), [
      [
        const Offset(0.25, 0.45),
        const Offset(0.25, 0.85),
        const Offset(0.75, 0.85),
        const Offset(0.75, 0.45),
        const Offset(0.25, 0.45),
      ],
    ]),
    GuidedStep('toit', const Color(0xFFE57373), [
      [
        const Offset(0.2, 0.45),
        const Offset(0.5, 0.18),
        const Offset(0.8, 0.45),
      ],
    ]),
    GuidedStep('porte', const Color(0xFFA1887F), [
      [
        const Offset(0.44, 0.85),
        const Offset(0.44, 0.62),
        const Offset(0.56, 0.62),
        const Offset(0.56, 0.85),
      ],
    ]),
  ]),
  GuidedDrawing('fleur', [
    GuidedStep('tige', const Color(0xFF81C784), [
      [const Offset(0.5, 0.9), const Offset(0.5, 0.48)],
    ]),
    GuidedStep('coeur', const Color(0xFFFFB74D), [
      _circle(const Offset(0.5, 0.36), 0.08),
    ]),
    GuidedStep('petales', const Color(0xFFF48FB1), [
      for (var i = 0; i < 5; i++)
        _circle(
          Offset(
            0.5 + 0.17 * math.cos(-math.pi / 2 + i * 2 * math.pi / 5),
            0.36 + 0.17 * math.sin(-math.pi / 2 + i * 2 * math.pi / 5),
          ),
          0.075,
        ),
    ]),
  ]),
  GuidedDrawing('poisson', [
    GuidedStep('corps', const Color(0xFF64B5F6), [
      _ellipse(const Offset(0.45, 0.5), 0.28, 0.18),
    ]),
    GuidedStep('queue', const Color(0xFFFFB74D), [
      [
        const Offset(0.72, 0.5),
        const Offset(0.9, 0.34),
        const Offset(0.9, 0.66),
        const Offset(0.72, 0.5),
      ],
    ]),
    GuidedStep('oeil', const Color(0xFF546E7A), [
      _circle(const Offset(0.3, 0.46), 0.035),
    ]),
  ]),
];

GuidedDrawing? guidedDrawingById(String id) {
  for (final drawing in guidedDrawings) {
    if (drawing.id == id) return drawing;
  }
  return null;
}

/// Des points tous les [spacing] le long de [path] (pour vérifier le tracé).
List<Offset> samplePath(List<Offset> path, {double spacing = 0.02}) {
  final samples = <Offset>[];
  for (var i = 0; i + 1 < path.length; i++) {
    final a = path[i];
    final b = path[i + 1];
    final steps = math.max(1, ((b - a).distance / spacing).ceil());
    for (var s = 0; s < steps; s++) {
      samples.add(Offset.lerp(a, b, s / steps)!);
    }
  }
  if (path.isNotEmpty) samples.add(path.last);
  return samples;
}

/// La part (0 à 1) des points de [step] que les [traced] couvrent, à
/// [tolerance] près (large pour les petits doigts).
double stepCoverage(
  GuidedStep step,
  List<Offset> traced, {
  double tolerance = 0.06,
}) {
  final targets = [for (final path in step.paths) ...samplePath(path)];
  if (targets.isEmpty) return 1;
  final limit = tolerance * tolerance;
  var covered = 0;
  for (final t in targets) {
    for (final p in traced) {
      if ((p - t).distanceSquared <= limit) {
        covered++;
        break;
      }
    }
  }
  return covered / targets.length;
}

/// Peint des chemins : pleins (étape finie) ou en pointillés gris (étape à
/// suivre).
void paintGuidePaths(
  Canvas canvas,
  Size size,
  List<List<Offset>> paths, {
  required Color color,
  required double width,
  bool dotted = false,
}) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  for (final path in paths) {
    final points = [
      for (final p in path) Offset(p.dx * size.width, p.dy * size.height),
    ];
    if (dotted) {
      final dot = Paint()..color = color;
      for (final s in samplePath(path, spacing: 0.035)) {
        canvas.drawCircle(
          Offset(s.dx * size.width, s.dy * size.height),
          width / 2,
          dot,
        );
      }
      continue;
    }
    final p = Path()..moveTo(points.first.dx, points.first.dy);
    for (final q in points.skip(1)) {
      p.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(p, paint);
  }
}

/// La miniature d'un dessin guidé fini.
class GuidedThumbnailPainter extends CustomPainter {
  const GuidedThumbnailPainter(this.drawing);

  final GuidedDrawing drawing;

  @override
  void paint(Canvas canvas, Size size) {
    final side = Size.square(size.shortestSide);
    for (final step in drawing.steps) {
      paintGuidePaths(
        canvas,
        side,
        step.paths,
        color: step.color,
        width: side.width * 0.03,
      );
    }
  }

  @override
  bool shouldRepaint(GuidedThumbnailPainter old) => old.drawing != drawing;
}
