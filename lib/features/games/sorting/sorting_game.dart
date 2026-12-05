import 'dart:math';

import 'package:flutter/material.dart';

import '../game_rules.dart';

/// Les couleurs du jeu de tri (douces mais bien distinctes). Le nom est
/// dans les traductions : `games.sorting.colors.{name}`.
enum SortColor {
  rouge(Color(0xFFE57373)),
  bleu(Color(0xFF64B5F6)),
  jaune(Color(0xFFFFD54F)),
  vert(Color(0xFF81C784)),
  orange(Color(0xFFFFB067)),
  violet(Color(0xFFB39DDB));

  const SortColor(this.color);
  final Color color;
}

/// Les formes du jeu de tri : `games.sorting.shapes.{name}`.
enum SortShape {
  rond,
  carre,
  triangle,
  etoile,
  coeur,
  losange,
  hexagone,
  ovale,
}

/// Un objet à ranger.
class SortItem {
  const SortItem(this.color, this.shape);

  final SortColor color;
  final SortShape shape;

  @override
  bool operator ==(Object other) =>
      other is SortItem && other.color == color && other.shape == shape;

  @override
  int get hashCode => Object.hash(color, shape);
}

/// Un panier : une couleur (niveaux 1–2) ou une forme (niveau 3).
class SortBasket {
  const SortBasket.color(SortColor this.color) : shape = null;
  const SortBasket.shape(SortShape this.shape) : color = null;

  final SortColor? color;
  final SortShape? shape;

  String get id => color?.name ?? shape!.name;

  bool accepts(SortItem item) =>
      color != null ? item.color == color : item.shape == shape;
}

/// Une partie : les paniers et les 10 objets à ranger.
class SortingRound {
  const SortingRound(this.baskets, this.items);

  final List<SortBasket> baskets;
  final List<SortItem> items;

  /// Le tri se fait par forme (niveau 3) ou par couleur.
  bool get byShape => baskets.first.shape != null;
}

/// Niveau 1 : 2 paniers de couleur ; niveau 2 : 3 paniers de couleur ;
/// niveau 3 : 4 paniers de forme, tirées parmi les 8 (les objets ont des
/// couleurs variées, pour trier vraiment par forme). Jamais deux objets de suite qui vont
/// dans le même panier.
SortingRound buildSortingRound({required int level, required Random random}) {
  final count = GameRules.choicesForLevel(level);
  if (level >= 3) {
    final chosen = ([
      ...SortShape.values,
    ]..shuffle(random)).take(count).toList();
    final baskets = [for (final shape in chosen) SortBasket.shape(shape)];
    final shapes = drawWithoutRepeat(
      chosen,
      GameRules.questionsPerGame,
      random,
    );
    return SortingRound(baskets, [
      for (final shape in shapes)
        SortItem(
          SortColor.values[random.nextInt(SortColor.values.length)],
          shape,
        ),
    ]);
  }

  final colors = ([...SortColor.values]..shuffle(random)).take(count).toList();
  final picked = drawWithoutRepeat(colors, GameRules.questionsPerGame, random);
  return SortingRound(
    [for (final color in colors) SortBasket.color(color)],
    [
      for (final color in picked)
        SortItem(
          color,
          SortShape.values[random.nextInt(SortShape.values.length)],
        ),
    ],
  );
}

/// Dessine une forme pleine (objet) ou en pointillés clairs (panier).
class SortShapePainter extends CustomPainter {
  const SortShapePainter(this.shape, this.color, {this.outline = false});

  final SortShape shape;
  final Color color;
  final bool outline;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = outline ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.round;
    final rect = Offset.zero & size;
    final center = rect.center;
    final r = size.shortestSide / 2 - (outline ? 4 : 0);

    switch (shape) {
      case SortShape.rond:
        canvas.drawCircle(center, r, paint);
      case SortShape.carre:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center, width: r * 1.8, height: r * 1.8),
            Radius.circular(r * 0.15),
          ),
          paint,
        );
      case SortShape.triangle:
        canvas.drawPath(
          Path()
            ..moveTo(center.dx, center.dy - r)
            ..lineTo(center.dx + r, center.dy + r * 0.85)
            ..lineTo(center.dx - r, center.dy + r * 0.85)
            ..close(),
          paint,
        );
      case SortShape.etoile:
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final radius = i.isEven ? r : r * 0.45;
          final angle = -pi / 2 + i * pi / 5;
          final point = Offset(
            center.dx + radius * cos(angle),
            center.dy + radius * sin(angle),
          );
          i == 0
              ? path.moveTo(point.dx, point.dy)
              : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path..close(), paint);
      case SortShape.coeur:
        final top = center.dy - r * 0.45;
        canvas.drawPath(
          Path()
            ..moveTo(center.dx, center.dy + r * 0.9)
            ..cubicTo(
              center.dx - r * 1.3,
              center.dy + r * 0.05,
              center.dx - r * 0.9,
              top - r * 0.75,
              center.dx,
              top,
            )
            ..cubicTo(
              center.dx + r * 0.9,
              top - r * 0.75,
              center.dx + r * 1.3,
              center.dy + r * 0.05,
              center.dx,
              center.dy + r * 0.9,
            )
            ..close(),
          paint,
        );
      case SortShape.losange:
        canvas.drawPath(
          Path()
            ..moveTo(center.dx, center.dy - r)
            ..lineTo(center.dx + r * 0.75, center.dy)
            ..lineTo(center.dx, center.dy + r)
            ..lineTo(center.dx - r * 0.75, center.dy)
            ..close(),
          paint,
        );
      case SortShape.hexagone:
        final path = Path();
        for (var i = 0; i < 6; i++) {
          final angle = i * pi / 3;
          final point = Offset(
            center.dx + r * cos(angle),
            center.dy + r * sin(angle),
          );
          i == 0
              ? path.moveTo(point.dx, point.dy)
              : path.lineTo(point.dx, point.dy);
        }
        canvas.drawPath(path..close(), paint);
      case SortShape.ovale:
        canvas.drawOval(
          Rect.fromCenter(center: center, width: r * 2, height: r * 1.3),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(SortShapePainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.color != color ||
      oldDelegate.outline != outline;
}

/// Un objet dessiné.
class SortShapeView extends StatelessWidget {
  const SortShapeView({
    super.key,
    required this.shape,
    required this.color,
    required this.size,
    this.outline = false,
  });

  final SortShape shape;
  final Color color;
  final double size;
  final bool outline;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: SortShapePainter(shape, color, outline: outline),
      ),
    );
  }
}
