import 'dart:math';

import 'package:flutter/material.dart';

/// Un œil du visage dessiné.
enum EyeLook { open, wide, closed, squint }

/// La bouche du visage dessiné.
enum MouthLook { smile, bigSmile, flat, open, wide, oh, frown }

/// Les sourcils du visage dessiné.
enum BrowLook { none, raised, angry, sad }

/// Une expression à imiter : ce que montre le visage dessiné.
class FaceLook {
  const FaceLook({
    this.leftEye = EyeLook.open,
    this.rightEye = EyeLook.open,
    this.mouth = MouthLook.flat,
    this.brows = BrowLook.none,
    this.tilt = 0,
    this.sleepy = false,
  });

  final EyeLook leftEye;
  final EyeLook rightEye;
  final MouthLook mouth;
  final BrowLook brows;

  /// Tête penchée, en radians.
  final double tilt;

  /// Petits « z » de sommeil.
  final bool sleepy;
}

/// Le visage à imiter, dessiné par l'app : il montre exactement ce que la
/// caméra attend (et marche sans Internet).
class MirrorFace extends StatelessWidget {
  const MirrorFace({super.key, required this.look});

  final FaceLook look;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(painter: _FacePainter(look)),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.look);

  final FaceLook look;

  static const Color _skin = Color(0xFFFFD45C);
  static const Color _rim = Color(0xFFE0A800);
  static const Color _ink = Color(0xFF3B2A1A);
  static const Color _mouth = Color(0xFF8E2F3B);

  @override
  void paint(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final c = Offset(size.width / 2, size.height / 2);
    final r = s * 0.42;

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(look.tilt);

    // Le visage, avec une petite ombre dessous.
    canvas.drawCircle(
      Offset(0, r * 0.06),
      r,
      Paint()..color = Colors.black.withValues(alpha: 0.08),
    );
    canvas.drawCircle(Offset.zero, r, Paint()..color = _skin);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..color = _rim
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.05,
    );
    // Joues.
    final cheek = Paint()..color = const Color(0x33FF6F61);
    canvas.drawCircle(Offset(-r * 0.55, r * 0.22), r * 0.13, cheek);
    canvas.drawCircle(Offset(r * 0.55, r * 0.22), r * 0.13, cheek);

    final line = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.07;

    _eye(canvas, Offset(-r * 0.36, -r * 0.18), r, look.leftEye, line);
    _eye(canvas, Offset(r * 0.36, -r * 0.18), r, look.rightEye, line);
    _brows(canvas, r, line);
    _drawMouth(canvas, r, line);
    canvas.restore();

    if (look.sleepy) _zzz(canvas, c, r);
  }

  void _eye(Canvas canvas, Offset at, double r, EyeLook eye, Paint line) {
    switch (eye) {
      case EyeLook.open:
        canvas.drawOval(
          Rect.fromCenter(center: at, width: r * 0.16, height: r * 0.22),
          Paint()..color = _ink,
        );
      case EyeLook.wide:
        canvas.drawCircle(at, r * 0.17, Paint()..color = Colors.white);
        canvas.drawCircle(at, r * 0.17, line..strokeWidth = r * 0.04);
        canvas.drawCircle(at, r * 0.08, Paint()..color = _ink);
        line.strokeWidth = r * 0.07;
      case EyeLook.closed:
        canvas.drawArc(
          Rect.fromCenter(center: at, width: r * 0.26, height: r * 0.18),
          0.15,
          pi - 0.3,
          false,
          line,
        );
      case EyeLook.squint:
        canvas.drawLine(
          at + Offset(-r * 0.13, 0),
          at + Offset(r * 0.13, 0),
          line,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: at + Offset(0, r * 0.03),
            width: r * 0.14,
            height: r * 0.07,
          ),
          Paint()..color = _ink,
        );
    }
  }

  void _brows(Canvas canvas, double r, Paint line) {
    final y = -r * 0.42;
    final w = r * 0.15;
    final paint = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * 0.06;
    for (final side in const [-1.0, 1.0]) {
      final x = side * r * 0.36;
      switch (look.brows) {
        case BrowLook.none:
          break;
        case BrowLook.raised:
          canvas.drawArc(
            Rect.fromCenter(
              center: Offset(x, y - r * 0.06),
              width: w * 2,
              height: r * 0.16,
            ),
            pi + 0.3,
            pi - 0.6,
            false,
            paint,
          );
        case BrowLook.angry:
          // Les sourcils descendent vers le nez.
          canvas.drawLine(
            Offset(x + side * w, y - r * 0.06),
            Offset(x - side * w, y + r * 0.08),
            paint,
          );
        case BrowLook.sad:
          // Les sourcils montent vers le nez.
          canvas.drawLine(
            Offset(x + side * w, y + r * 0.04),
            Offset(x - side * w, y - r * 0.08),
            paint,
          );
      }
    }
  }

  void _drawMouth(Canvas canvas, double r, Paint line) {
    final at = Offset(0, r * 0.38);
    final fill = Paint()..color = _mouth;
    switch (look.mouth) {
      case MouthLook.smile:
        canvas.drawArc(
          Rect.fromCenter(
            center: at - Offset(0, r * 0.12),
            width: r * 0.7,
            height: r * 0.4,
          ),
          0.25,
          pi - 0.5,
          false,
          line,
        );
      case MouthLook.bigSmile:
        final rect = Rect.fromCenter(
          center: at - Offset(0, r * 0.08),
          width: r * 0.8,
          height: r * 0.55,
        );
        final path = Path()..addArc(rect, 0, pi);
        path.close();
        canvas.drawPath(path, fill);
        // Les dents.
        canvas.save();
        canvas.clipPath(path);
        canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.center.dy, rect.width, r * 0.09),
          Paint()..color = Colors.white,
        );
        canvas.restore();
        canvas.drawPath(path, line..strokeWidth = r * 0.04);
        line.strokeWidth = r * 0.07;
      case MouthLook.flat:
        canvas.drawLine(
          at + Offset(-r * 0.25, 0),
          at + Offset(r * 0.25, 0),
          line,
        );
      case MouthLook.open:
        canvas.drawOval(
          Rect.fromCenter(center: at, width: r * 0.42, height: r * 0.3),
          fill,
        );
      case MouthLook.wide:
        canvas.drawOval(
          Rect.fromCenter(
            center: at + Offset(0, r * 0.04),
            width: r * 0.42,
            height: r * 0.5,
          ),
          fill,
        );
      case MouthLook.oh:
        canvas.drawOval(
          Rect.fromCenter(center: at, width: r * 0.22, height: r * 0.28),
          fill,
        );
      case MouthLook.frown:
        canvas.drawArc(
          Rect.fromCenter(
            center: at + Offset(0, r * 0.1),
            width: r * 0.6,
            height: r * 0.34,
          ),
          pi + 0.3,
          pi - 0.6,
          false,
          line,
        );
    }
  }

  /// Trois « z » de sommeil, dessinés en traits (pas besoin de police).
  void _zzz(Canvas canvas, Offset c, double r) {
    final paint = Paint()
      ..color = const Color(0xFF7E5BC2)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final (i, size) in const [0.13, 0.17, 0.21].indexed) {
      final w = r * size;
      final at = c + Offset(r * (0.68 + 0.2 * i), -r * (0.72 + 0.26 * i));
      paint.strokeWidth = w * 0.22;
      canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy)
          ..lineTo(at.dx + w, at.dy)
          ..lineTo(at.dx, at.dy + w)
          ..lineTo(at.dx + w, at.dy + w),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) => old.look != look;
}
