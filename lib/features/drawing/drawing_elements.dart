import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/pictogram_image.dart';

/// Un élément du dessin, dans l'ordre où il a été posé (« Annuler »
/// retire le dernier). Les positions sont en fractions de la toile (0 à
/// 1) : le dessin garde sa forme si l'écran tourne.
sealed class DrawElement {
  const DrawElement();

  Map<String, dynamic> toJson();

  /// `null` pour un élément d'une version plus récente.
  static DrawElement? fromJson(Map<dynamic, dynamic> map) {
    return switch (map['k']) {
      'trait' => Stroke.fromJson(map),
      'tampon' => Stamp.fromJson(map),
      'forme' => ShapeMark.fromJson(map),
      _ => null,
    };
  }
}

double _round(double v) => (v * 10000).roundToDouble() / 10000;

/// Un trait au doigt : la liste de ses points. En mode miroir, il est
/// aussi dessiné de l'autre côté de la toile.
class Stroke extends DrawElement {
  Stroke({
    required this.color,
    required this.width,
    this.eraser = false,
    this.mirror = false,
  });

  final List<Offset> points = [];
  final Color color;

  /// Épaisseur, en fraction du petit côté de la toile.
  final double width;

  /// La gomme peint avec la couleur de la feuille.
  final bool eraser;
  final bool mirror;

  @override
  Map<String, dynamic> toJson() => {
    'k': 'trait',
    'c': color.toARGB32(),
    'w': width,
    if (eraser) 'e': true,
    if (mirror) 'm': true,
    'p': [
      for (final p in points) ...[_round(p.dx), _round(p.dy)],
    ],
  };

  factory Stroke.fromJson(Map<dynamic, dynamic> map) {
    final stroke = Stroke(
      color: Color((map['c'] as num?)?.toInt() ?? 0xFF000000),
      width: (map['w'] as num?)?.toDouble() ?? 0.03,
      eraser: map['e'] == true,
      mirror: map['m'] == true,
    );
    final flat = [
      for (final v in map['p'] as List? ?? const []) (v as num).toDouble(),
    ];
    for (var i = 0; i + 1 < flat.length; i += 2) {
      stroke.points.add(Offset(flat[i], flat[i + 1]));
    }
    return stroke;
  }
}

/// Un tampon : un pictogramme ou l'avatar de l'enfant posé sur le dessin.
/// Sa taille change avec le rond violet.
class Stamp extends DrawElement {
  Stamp({required this.image, required this.center, this.size = 0.22});

  final String image;
  final Offset center;

  /// Taille, en fraction du petit côté de la toile.
  double size;

  @override
  Map<String, dynamic> toJson() => {
    'k': 'tampon',
    'i': image,
    'x': _round(center.dx),
    'y': _round(center.dy),
    's': _round(size),
  };

  factory Stamp.fromJson(Map<dynamic, dynamic> map) => Stamp(
    image: map['i'] as String? ?? '',
    center: Offset(
      (map['x'] as num?)?.toDouble() ?? 0.5,
      (map['y'] as num?)?.toDouble() ?? 0.5,
    ),
    size: (map['s'] as num?)?.toDouble() ?? 0.22,
  );
}

/// Les formes simples à poser puis à remplir de couleurs.
const List<String> shapeKinds = [
  'rond',
  'carre',
  'triangle',
  'etoile',
  'coeur',
];

/// Une forme posée sur le dessin (contour de la couleur choisie).
class ShapeMark extends DrawElement {
  ShapeMark({
    required this.shape,
    required this.center,
    required this.color,
    this.size = 0.3,
  });

  final String shape;
  final Offset center;
  final Color color;
  double size;

  @override
  Map<String, dynamic> toJson() => {
    'k': 'forme',
    'f': shape,
    'x': _round(center.dx),
    'y': _round(center.dy),
    's': _round(size),
    'c': color.toARGB32(),
  };

  factory ShapeMark.fromJson(Map<dynamic, dynamic> map) => ShapeMark(
    shape: map['f'] as String? ?? 'rond',
    center: Offset(
      (map['x'] as num?)?.toDouble() ?? 0.5,
      (map['y'] as num?)?.toDouble() ?? 0.5,
    ),
    size: (map['s'] as num?)?.toDouble() ?? 0.3,
    color: Color((map['c'] as num?)?.toInt() ?? 0xFF546E7A),
  );
}

/// Le contour d'une forme de [shapeKinds] dans le carré [box].
Path shapePath(String shape, Rect box) {
  final c = box.center;
  final r = box.width / 2;
  switch (shape) {
    case 'carre':
      return Path()..addRRect(
        RRect.fromRectAndRadius(
          box.deflate(r * 0.08),
          Radius.circular(r * 0.12),
        ),
      );
    case 'triangle':
      return Path()
        ..moveTo(c.dx, box.top + r * 0.1)
        ..lineTo(box.right - r * 0.05, box.bottom - r * 0.15)
        ..lineTo(box.left + r * 0.05, box.bottom - r * 0.15)
        ..close();
    case 'etoile':
      final path = Path();
      for (var i = 0; i < 10; i++) {
        final angle = -math.pi / 2 + i * math.pi / 5;
        final radius = i.isEven ? r * 0.95 : r * 0.42;
        final p =
            c + Offset(radius * math.cos(angle), radius * math.sin(angle));
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      return path..close();
    case 'coeur':
      return Path()
        ..moveTo(c.dx, box.bottom - r * 0.12)
        ..cubicTo(
          box.left - r * 0.1,
          c.dy + r * 0.1,
          box.left + r * 0.1,
          box.top - r * 0.1,
          c.dx,
          box.top + r * 0.38,
        )
        ..cubicTo(
          box.right - r * 0.1,
          box.top - r * 0.1,
          box.right + r * 0.1,
          c.dy + r * 0.1,
          c.dx,
          box.bottom - r * 0.12,
        )
        ..close();
    default:
      return Path()..addOval(box.deflate(r * 0.05));
  }
}

/// Les feuilles proposées.
enum Paper {
  white(Colors.white),
  cream(Color(0xFFFFF6E3)),
  dots(Colors.white);

  const Paper(this.color);

  /// Couleur de fond (et de la gomme).
  final Color color;

  static Paper fromName(String? name) =>
      values.firstWhere((p) => p.name == name, orElse: () => white);
}

/// Les éléments du dessin sur leur feuille, dans l'ordre : chaque suite
/// de traits et de formes est peinte d'un coup, les tampons sont posés
/// par-dessus ce qui est avant eux et sous ce qui vient après.
class DrawingLayers extends StatelessWidget {
  const DrawingLayers({
    super.key,
    required this.elements,
    required this.size,
    this.paper = Paper.white,
  });

  final List<DrawElement> elements;
  final Size size;
  final Paper paper;

  @override
  Widget build(BuildContext context) {
    final short = math.min(size.width, size.height);
    final layers = <Widget>[
      Positioned.fill(child: CustomPaint(painter: _PaperPainter(paper))),
    ];
    var run = <DrawElement>[];
    void flush() {
      if (run.isEmpty) return;
      layers.add(
        Positioned.fill(
          child: CustomPaint(painter: _ElementsPainter(run, paper.color)),
        ),
      );
      run = [];
    }

    for (final element in elements) {
      switch (element) {
        case Stroke() || ShapeMark():
          run.add(element);
        case Stamp():
          flush();
          final side = short * element.size;
          layers.add(
            Positioned(
              left: element.center.dx * size.width - side / 2,
              top: element.center.dy * size.height - side / 2,
              width: side,
              height: side,
              child: ExcludeSemantics(child: PictogramImage(element.image)),
            ),
          );
      }
    }
    flush();
    return Stack(children: layers);
  }
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter(this.paper);

  final Paper paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paper.color);
    if (paper != Paper.dots) return;
    final dot = Paint()..color = const Color(0xFFD9CFE9);
    final step = math.min(size.width, size.height) / 16;
    for (var y = step / 2; y < size.height; y += step) {
      for (var x = step / 2; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.8, dot);
      }
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) => old.paper != paper;
}

/// Peint les traits et les formes de [elements] (pas les tampons) : pour
/// les écrans qui dessinent eux-mêmes leur image (« Dessine avec moi »).
void paintElements(
  Canvas canvas,
  Size size,
  List<DrawElement> elements, {
  Color paperColor = Colors.white,
}) => _ElementsPainter(elements, paperColor).paint(canvas, size);

class _ElementsPainter extends CustomPainter {
  _ElementsPainter(this.elements, this.paperColor);

  final List<DrawElement> elements;
  final Color paperColor;

  @override
  void paint(Canvas canvas, Size size) {
    final short = math.min(size.width, size.height);
    for (final element in elements) {
      switch (element) {
        case Stroke():
          _stroke(canvas, size, short, element, mirrored: false);
          if (element.mirror) {
            _stroke(canvas, size, short, element, mirrored: true);
          }
        case ShapeMark():
          final side = short * element.size;
          final box = Rect.fromCenter(
            center: Offset(
              element.center.dx * size.width,
              element.center.dy * size.height,
            ),
            width: side,
            height: side,
          );
          canvas.drawPath(
            shapePath(element.shape, box),
            Paint()
              ..color = element.color
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(4, short * 0.018)
              ..strokeJoin = StrokeJoin.round,
          );
        case Stamp():
          break;
      }
    }
  }

  void _stroke(
    Canvas canvas,
    Size size,
    double short,
    Stroke stroke, {
    required bool mirrored,
  }) {
    final paint = Paint()
      ..color = stroke.eraser ? paperColor : stroke.color
      ..strokeWidth = stroke.width * short
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final points = [
      for (final p in stroke.points)
        Offset((mirrored ? 1 - p.dx : p.dx) * size.width, p.dy * size.height),
    ];
    if (points.isEmpty) return;
    if (points.length == 1) {
      canvas.drawCircle(
        points.first,
        paint.strokeWidth / 2,
        paint..style = PaintingStyle.fill,
      );
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, paint);
  }

  /// Les traits sont modifiés en place pendant le tracé : toujours
  /// repeindre (la liste est petite).
  @override
  bool shouldRepaint(_ElementsPainter old) => true;
}
