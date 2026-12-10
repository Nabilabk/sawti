import 'dart:math';

import 'package:flutter/material.dart';

import '../../../data/seed/scenes.dart';

/// Le décor d'une scène de « Cherche et trouve », dessiné par l'app (pas
/// d'image à télécharger) : murs et sols en dégradé, lumière de la
/// fenêtre, meubles avec leur ombre, et des petits détails (cadres,
/// plantes, horloge…). Chaque objet à trouver est posé sur une surface :
/// étagère, plan de travail, table, lit, herbe. Plus sombre en mode
/// sombre. Couleurs douces, sans motif qui scintille.
class ScenePainter extends CustomPainter {
  const ScenePainter(this.kind, {this.dark = false});

  final SceneKind kind;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final d = _Draw(canvas, size);
    switch (kind) {
      case SceneKind.cuisine:
        _kitchen(d);
      case SceneKind.chambre:
        _bedroom(d);
      case SceneKind.parc:
        _park(d);
      case SceneKind.classe:
        _classroom(d);
      case SceneKind.salleDeBain:
        _bathroom(d);
    }
    if (dark) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0x55000000),
      );
    }
  }

  // --- La cuisine ---------------------------------------------------------

  void _kitchen(_Draw d) {
    d.wall(0.6, const Color(0xFFFFF6E2), const Color(0xFFFCE6C4));
    // Le carrelage derrière le plan de travail.
    d.rect(0.52, 0.34, 0.48, 0.18, const Color(0xFFFFFCF5));
    d.grid(d.r(0.52, 0.34, 0.48, 0.18), 8, 3, const Color(0x14000000));
    d.checkerFloor(
      0.6,
      const Color(0xFFEBD6B4),
      const Color(0xFFDDC39C),
      cols: 10,
      rows: 4,
    );
    d.baseboard(0.6, const Color(0xFFD9BC92));
    d.window(d.r(0.06, 0.08, 0.24, 0.28), curtain: const Color(0xFFF2A0A0));
    d.lightBeam(0.06, 0.30, 0.6);
    d.clock(0.42, 0.13, 0.045);
    // La barre à ustensiles : une louche et une spatule.
    d.line(0.33, 0.30, 0.50, 0.30, 0.008, const Color(0xFF9AA3AD));
    d.utensil(0.37, 0.30, ladle: true);
    d.utensil(0.45, 0.30, ladle: false);
    d.shelf(0.55, 0.22, 0.43);
    // Le plan de travail et ses placards.
    d.shadowUnder(0.52, 1.0, 0.995, 0.02);
    d.rrect(0.52, 0.555, 0.48, 0.445, 0, const Color(0xFFE6CBA6));
    d.rrect(0.515, 0.52, 0.49, 0.038, 0.004, const Color(0xFFB98B5E));
    d.rect(0.515, 0.548, 0.49, 0.01, const Color(0xFF9C7248));
    for (final x in [0.535, 0.69, 0.845]) {
      d.rrect(x, 0.59, 0.14, 0.36, 0.008, const Color(0xFFEFD8B8));
      d.stroke(d.r(x, 0.59, 0.14, 0.36), const Color(0x22000000), 0.003);
      d.rrect(x + 0.06, 0.61, 0.02, 0.012, 0.003, const Color(0xFF9AA3AD));
    }
    d.table(0.04, 0.72, 0.46, cloth: const Color(0xFFF7B5B5));
    d.plant(0.47, 0.95, 0.05);
  }

  // --- La chambre ---------------------------------------------------------

  void _bedroom(_Draw d) {
    d.wall(0.62, const Color(0xFFE8F1FC), const Color(0xFFD5E5F7));
    d.dots(d.r(0, 0, 1, 0.6), const Color(0x33FFFFFF), 14, 7);
    d.planks(0.62, const Color(0xFFDDBE93), const Color(0x1F5A3A1A));
    d.baseboard(0.62, const Color(0xFFF4F7FB));
    d.window(d.r(0.42, 0.08, 0.18, 0.26), curtain: const Color(0xFFFFD27A));
    d.lightBeam(0.42, 0.60, 0.62);
    // Un dessin d'enfant au-dessus du lit.
    d.picture(d.r(0.13, 0.13, 0.15, 0.17));
    d.shelf(0.62, 0.27, 0.34);
    // Le tapis.
    d.oval(0.36, 0.78, 0.5, 0.18, const Color(0xFFF6C9C9));
    d.ovalStroke(0.39, 0.8, 0.44, 0.14, const Color(0x66FFFFFF), 0.006);
    // Le lit : tête de lit, couette, oreiller.
    d.shadowUnder(0.03, 0.49, 0.75, 0.025);
    d.rrect(0.03, 0.40, 0.045, 0.36, 0.012, const Color(0xFFB98B5E));
    d.vGradient(
      d.r(0.05, 0.56, 0.42, 0.18),
      const Color(0xFFA9CDEE),
      const Color(0xFF86B3E0),
      radius: 0.02,
    );
    for (var i = 1; i < 4; i++) {
      d.line(
        0.07 + i * 0.1,
        0.58,
        0.07 + i * 0.1,
        0.73,
        0.004,
        const Color(0x40FFFFFF),
      );
    }
    d.rrect(0.08, 0.525, 0.11, 0.06, 0.02, const Color(0xFFFFFFFF));
    d.rect(0.44, 0.74, 0.02, 0.03, const Color(0xFF9C7248));
    // La table de chevet et sa lampe.
    d.shadowUnder(0.475, 0.565, 0.645, 0.015);
    d.rrect(0.48, 0.52, 0.08, 0.12, 0.006, const Color(0xFFC9A27A));
    d.rrect(0.508, 0.575, 0.024, 0.01, 0.003, const Color(0xFF8B6244));
    d.rect(0.516, 0.46, 0.008, 0.06, const Color(0xFF8B6244));
    d.lampShade(0.52, 0.44);
  }

  // --- Le parc ------------------------------------------------------------

  void _park(_Draw d) {
    d.vGradient(
      d.r(0, 0, 1, 0.47),
      const Color(0xFFB8DEF8),
      const Color(0xFFE6F4FD),
    );
    d.sun(0.9, 0.1, 0.05);
    d.cloud(0.36, 0.11, 0.07);
    d.cloud(0.62, 0.06, 0.05);
    // Les collines au loin.
    d.oval(-0.1, 0.34, 0.6, 0.26, const Color(0xFF9CCB86));
    d.oval(0.35, 0.36, 0.8, 0.24, const Color(0xFF8DC27A));
    d.vGradient(
      d.r(0, 0.45, 1, 0.55),
      const Color(0xFFAEDC90),
      const Color(0xFF8BC56E),
    );
    // La route, où roulent le vélo et la voiture.
    d.rect(0.5, 0.43, 0.5, 0.07, const Color(0xFFB7BEC6));
    for (var x = 0.53; x < 1; x += 0.08) {
      d.rect(x, 0.462, 0.04, 0.006, const Color(0xCCFFFFFF));
    }
    // L'allée.
    final path = Path()
      ..moveTo(0.35 * d.w, d.h)
      ..quadraticBezierTo(0.5 * d.w, 0.6 * d.h, 0.48 * d.w, 0.5 * d.h)
      ..lineTo(0.56 * d.w, 0.5 * d.h)
      ..quadraticBezierTo(0.62 * d.w, 0.62 * d.h, 0.58 * d.w, d.h)
      ..close();
    d.canvas.drawPath(path, Paint()..color = const Color(0xFFF0E2C0));
    // La barrière.
    for (var x = 0.24; x < 0.46; x += 0.04) {
      d.rrect(x, 0.39, 0.012, 0.09, 0.003, const Color(0xFFFFFFFF));
    }
    d.rect(0.235, 0.41, 0.22, 0.01, const Color(0xFFFFFFFF));
    d.rect(0.235, 0.45, 0.22, 0.01, const Color(0xFFFFFFFF));
    d.tufts();
    for (final (x, y, color) in const [
      (0.05, 0.70, Color(0xFFF59AB0)),
      (0.33, 0.93, Color(0xFFFFE07A)),
      (0.47, 0.70, Color(0xFFFFFFFF)),
      (0.95, 0.88, Color(0xFFF59AB0)),
      (0.08, 0.96, Color(0xFFFFFFFF)),
      (0.97, 0.66, Color(0xFFFFE07A)),
    ]) {
      d.flower(x, y, color);
    }
    // Le buisson et l'arbre.
    d.oval(0.92, 0.47, 0.1, 0.07, const Color(0xFF6DB35A));
    d.shadowUnder(0.11, 0.23, 0.56, 0.02);
    d.hGradient(
      d.r(0.15, 0.26, 0.04, 0.3),
      const Color(0xFF9A7050),
      const Color(0xFF7A5438),
    );
    d.circle(0.12, 0.25, 0.08, const Color(0xFF5DAA4C));
    d.circle(0.23, 0.25, 0.08, const Color(0xFF5DAA4C));
    d.circle(0.17, 0.19, 0.11, const Color(0xFF6DBB5A));
    d.circle(0.14, 0.15, 0.05, const Color(0x337FFF7F));
    // La mare.
    d.oval(0.55, 0.775, 0.34, 0.17, const Color(0xFFCFC2A6));
    d.vGradient(
      d.r(0.565, 0.785, 0.31, 0.15),
      const Color(0xFF9DCDF2),
      const Color(0xFF79B6E8),
      oval: true,
    );
    d.ovalStroke(0.6, 0.81, 0.12, 0.04, const Color(0x80FFFFFF), 0.004);
  }

  // --- La classe ----------------------------------------------------------

  void _classroom(_Draw d) {
    d.wall(0.72, const Color(0xFFEAF5E5), const Color(0xFFDCEDD4));
    // Le soubassement et sa moulure.
    d.rect(0, 0.55, 1, 0.17, const Color(0xFFCFE3C6));
    d.rect(0, 0.545, 1, 0.012, const Color(0xFFB9D3AE));
    d.planks(0.72, const Color(0xFFD9C6A6), const Color(0x1F5A3A1A));
    d.baseboard(0.72, const Color(0xFFB9D3AE));
    d.window(d.r(0.03, 0.24, 0.18, 0.22), curtain: null);
    d.clock(0.12, 0.12, 0.04);
    // La guirlande de fanions.
    d.bunting(0.66, 0.86, 0.03);
    // Le tableau, sa craie et ses dessins.
    d.shadowUnder(0.28, 0.64, 0.39, 0.012);
    d.rrect(0.28, 0.08, 0.36, 0.3, 0.01, const Color(0xFFB98B5E));
    d.rect(0.295, 0.1, 0.33, 0.26, const Color(0xFF3E6B57));
    d.rect(0.28, 0.375, 0.36, 0.015, const Color(0xFF9C7248));
    const chalk = Color(0xBBFFFFFF);
    d.circleStroke(0.36, 0.2, 0.035, chalk, 0.005);
    d.triangleStroke(0.46, 0.2, 0.04, chalk);
    d.rectStroke(0.53, 0.165, 0.06, 0.07, chalk);
    d.line(0.33, 0.3, 0.58, 0.3, 0.005, chalk);
    // Le support de la cloche.
    d.rect(0.9, 0.04, 0.04, 0.008, const Color(0xFF8B6244));
    d.table(0.04, 0.68, 0.4);
    d.table(0.46, 0.68, 0.5);
  }

  // --- La salle de bain ---------------------------------------------------

  void _bathroom(_Draw d) {
    d.wall(0.66, const Color(0xFFE6F6FA), const Color(0xFFD3EDF3));
    d.grid(d.r(0, 0, 1, 0.66), 12, 7, const Color(0x16000000));
    d.checkerFloor(
      0.66,
      const Color(0xFFC6DFE6),
      const Color(0xFFB3D1DA),
      cols: 9,
      rows: 3,
    );
    d.baseboard(0.66, const Color(0xFFFFFFFF));
    d.window(d.r(0.22, 0.05, 0.14, 0.15), curtain: null);
    // La patère du pyjama.
    d.circle(0.1, 0.1, 0.012, const Color(0xFF8B6244));
    // Le miroir.
    d.rrect(0.5, 0.025, 0.22, 0.125, 0.03, const Color(0xFFFFFFFF));
    d.vGradient(
      d.r(0.51, 0.035, 0.2, 0.105),
      const Color(0xFFD7EEF8),
      const Color(0xFFB4DCEE),
      radius: 0.025,
    );
    d.line(0.53, 0.12, 0.57, 0.05, 0.006, const Color(0x99FFFFFF));
    // L'étagère en verre.
    d.shadowUnder(0.47, 0.75, 0.33, 0.01);
    d.rrect(0.47, 0.29, 0.28, 0.022, 0.005, const Color(0xFFF7FCFD));
    d.stroke(d.r(0.47, 0.29, 0.28, 0.022), const Color(0x22000000), 0.002);
    // Le lavabo.
    d.shadowUnder(0.54, 0.66, 0.68, 0.015);
    d.rect(0.58, 0.56, 0.04, 0.12, const Color(0xFFF2F6F7));
    d.rrect(0.52, 0.5, 0.16, 0.065, 0.025, const Color(0xFFFFFFFF));
    d.stroke(d.r(0.52, 0.5, 0.16, 0.065), const Color(0x1A000000), 0.002);
    // Le porte-serviette et la serviette rayée.
    d.line(0.78, 0.3, 0.96, 0.3, 0.008, const Color(0xFF9AA3AD));
    d.rrect(0.8, 0.3, 0.14, 0.18, 0.01, const Color(0xFFF7B5B5));
    for (final y in [0.38, 0.42]) {
      d.rect(0.8, y, 0.14, 0.012, const Color(0xCCFFFFFF));
    }
    d.plant(0.44, 0.7, 0.04);
    // Le tapis de bain.
    d.rrect(0.06, 0.84, 0.32, 0.08, 0.02, const Color(0xFF9FD4C7));
    for (var x = 0.08; x < 0.37; x += 0.025) {
      d.line(x, 0.92, x, 0.935, 0.003, const Color(0xFF9FD4C7));
    }
  }

  @override
  bool shouldRepaint(ScenePainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.dark != dark;
}

/// Outils de dessin en proportions de la scène (0 à 1).
class _Draw {
  _Draw(this.canvas, Size size) : w = size.width, h = size.height;

  final Canvas canvas;
  final double w;
  final double h;

  Rect r(double x, double y, double rw, double rh) =>
      Rect.fromLTWH(x * w, y * h, rw * w, rh * h);

  Offset p(double x, double y) => Offset(x * w, y * h);

  void rect(double x, double y, double rw, double rh, Color color) =>
      canvas.drawRect(r(x, y, rw, rh), Paint()..color = color);

  void rrect(
    double x,
    double y,
    double rw,
    double rh,
    double radius,
    Color color,
  ) => canvas.drawRRect(
    RRect.fromRectAndRadius(r(x, y, rw, rh), Radius.circular(radius * w)),
    Paint()..color = color,
  );

  void oval(double x, double y, double rw, double rh, Color color) =>
      canvas.drawOval(r(x, y, rw, rh), Paint()..color = color);

  void ovalStroke(
    double x,
    double y,
    double rw,
    double rh,
    Color color,
    double width,
  ) => canvas.drawOval(
    r(x, y, rw, rh),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * w,
  );

  void circle(double x, double y, double radius, Color color) =>
      canvas.drawCircle(p(x, y), radius * w, Paint()..color = color);

  void circleStroke(
    double x,
    double y,
    double radius,
    Color color,
    double width,
  ) => canvas.drawCircle(
    p(x, y),
    radius * w,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * w,
  );

  void triangleStroke(double x, double y, double s, Color color) {
    canvas.drawPath(
      Path()
        ..moveTo(x * w, (y - s) * h)
        ..lineTo((x + s) * w, (y + s * 0.8) * h)
        ..lineTo((x - s) * w, (y + s * 0.8) * h)
        ..close(),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.005 * w
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void rectStroke(double x, double y, double rw, double rh, Color color) =>
      stroke(r(x, y, rw, rh), color, 0.005);

  void stroke(Rect rect, Color color, double width) => canvas.drawRect(
    rect,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * w,
  );

  void line(
    double x1,
    double y1,
    double x2,
    double y2,
    double width,
    Color color,
  ) => canvas.drawLine(
    p(x1, y1),
    p(x2, y2),
    Paint()
      ..color = color
      ..strokeWidth = width * w
      ..strokeCap = StrokeCap.round,
  );

  void vGradient(
    Rect rect,
    Color top,
    Color bottom, {
    double radius = 0,
    bool oval = false,
  }) {
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ).createShader(rect);
    if (oval) {
      canvas.drawOval(rect, paint);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(radius * w)),
        paint,
      );
    }
  }

  void hGradient(Rect rect, Color left, Color right) => canvas.drawRect(
    rect,
    Paint()..shader = LinearGradient(colors: [left, right]).createShader(rect),
  );

  /// Le mur, plus clair en haut (la lumière vient du plafond).
  void wall(double floor, Color top, Color bottom) =>
      vGradient(r(0, 0, 1, floor), top, bottom);

  void baseboard(double floor, Color color) =>
      rect(0, floor - 0.012, 1, 0.014, color);

  void grid(Rect area, int cols, int rows, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = max(1, w * 0.0015);
    for (var c = 1; c < cols; c++) {
      final x = area.left + area.width * c / cols;
      canvas.drawLine(Offset(x, area.top), Offset(x, area.bottom), paint);
    }
    for (var row = 1; row < rows; row++) {
      final y = area.top + area.height * row / rows;
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), paint);
    }
  }

  /// Un sol en damier, un peu plus sombre devant.
  void checkerFloor(
    double floor,
    Color a,
    Color b, {
    required int cols,
    required int rows,
  }) {
    final tileW = 1 / cols;
    final tileH = (1 - floor) / rows;
    for (var row = 0; row < rows; row++) {
      for (var c = 0; c < cols; c++) {
        rect(
          c * tileW,
          floor + row * tileH,
          tileW,
          tileH,
          (row + c).isEven ? a : b,
        );
      }
    }
    vGradient(
      r(0, floor, 1, 1 - floor),
      const Color(0x00000000),
      const Color(0x14000000),
    );
  }

  /// Un parquet : lames horizontales, joints décalés.
  void planks(double floor, Color color, Color joint) {
    vGradient(
      r(0, floor, 1, 1 - floor),
      color,
      Color.lerp(color, Colors.black, 0.08)!,
    );
    const rows = 5;
    final rowH = (1 - floor) / rows;
    for (var row = 0; row < rows; row++) {
      final y = floor + row * rowH;
      if (row > 0) line(0, y, 1, y, 0.002, joint);
      for (var x = (row.isEven ? 0.12 : 0.28); x < 1; x += 0.32) {
        line(x, y, x, y + rowH, 0.002, joint);
      }
    }
  }

  /// Des petits points doux (papier peint).
  void dots(Rect area, Color color, int cols, int rows) {
    for (var row = 0; row < rows; row++) {
      for (var c = 0; c < cols; c++) {
        final x =
            area.left + area.width * (c + (row.isEven ? 0.25 : 0.75)) / cols;
        final y = area.top + area.height * (row + 0.5) / rows;
        canvas.drawCircle(Offset(x, y), w * 0.004, Paint()..color = color);
      }
    }
  }

  /// L'ombre douce d'un meuble sur le sol.
  void shadowUnder(double left, double right, double floorY, double depth) {
    canvas.drawOval(
      Rect.fromLTRB(
        left * w,
        (floorY - depth) * h,
        right * w,
        (floorY + depth) * h,
      ),
      Paint()
        ..color = const Color(0x24000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.008),
    );
  }

  void window(Rect rect, {Color? curtain}) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(w * 0.006)),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    final glass = rect.deflate(rect.width * 0.06);
    vGradient(glass, const Color(0xFF9FD3F5), const Color(0xFFD9EFFC));
    // Un nuage et une colline vus par la fenêtre (sans déborder du verre).
    canvas.save();
    canvas.clipRect(glass);
    canvas.drawOval(
      Rect.fromCenter(
        center: glass.topLeft + Offset(glass.width * 0.3, glass.height * 0.3),
        width: glass.width * 0.35,
        height: glass.height * 0.14,
      ),
      Paint()..color = const Color(0xCCFFFFFF),
    );
    canvas.drawOval(
      Rect.fromLTWH(
        glass.left - glass.width * 0.2,
        glass.bottom - glass.height * 0.25,
        glass.width * 1.4,
        glass.height * 0.5,
      ),
      Paint()..color = const Color(0xFFA6D78E),
    );
    canvas.restore();
    final frame = Paint()
      ..color = const Color(0xFFFFFFFF)
      ..strokeWidth = rect.width * 0.05;
    canvas.drawLine(rect.topCenter, rect.bottomCenter, frame);
    canvas.drawLine(rect.centerLeft, rect.centerRight, frame);
    // Le rebord.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          rect.left - rect.width * 0.06,
          rect.bottom - rect.height * 0.02,
          rect.width * 1.12,
          rect.height * 0.06,
        ),
        Radius.circular(w * 0.004),
      ),
      Paint()..color = const Color(0xFFF2F2F2),
    );
    if (curtain != null) {
      for (final left in [true, false]) {
        final x = left
            ? rect.left - rect.width * 0.1
            : rect.right - rect.width * 0.12;
        final path = Path()
          ..moveTo(x, rect.top - rect.height * 0.05)
          ..lineTo(x + rect.width * 0.22, rect.top - rect.height * 0.05)
          ..quadraticBezierTo(
            x + (left ? rect.width * 0.08 : rect.width * 0.14),
            rect.center.dy,
            x + rect.width * 0.11,
            rect.bottom + rect.height * 0.04,
          )
          ..lineTo(
            left ? x : x + rect.width * 0.22,
            rect.bottom + rect.height * 0.04,
          )
          ..close();
        canvas.drawPath(path, Paint()..color = curtain);
      }
      canvas.drawRect(
        Rect.fromLTWH(
          rect.left - rect.width * 0.14,
          rect.top - rect.height * 0.08,
          rect.width * 1.28,
          rect.height * 0.035,
        ),
        Paint()..color = const Color(0xFF9C7248),
      );
    }
  }

  /// La lumière de la fenêtre posée sur le sol.
  void lightBeam(double left, double right, double floor) {
    final path = Path()
      ..moveTo(left * w, floor * h)
      ..lineTo(right * w, floor * h)
      ..lineTo((right + 0.12) * w, (floor + 0.2) * h)
      ..lineTo((left + 0.18) * w, (floor + 0.2) * h)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0x22FFFFFF));
  }

  void clock(double x, double y, double radius) {
    circle(x, y, radius, const Color(0xFF7E68C9));
    circle(x, y, radius * 0.82, const Color(0xFFFFFFFF));
    line(x, y, x, y - radius * 0.55 * w / h, 0.005, const Color(0xFF2E3A45));
    line(x, y, x + radius * 0.4, y, 0.005, const Color(0xFF2E3A45));
    circle(x, y, radius * 0.1, const Color(0xFF2E3A45));
  }

  /// Une louche ou une spatule accrochée à la barre.
  void utensil(double x, double y, {required bool ladle}) {
    const metal = Color(0xFFA8B2BD);
    line(x, y, x, y + 0.1, 0.006, metal);
    if (ladle) {
      canvas.drawArc(
        Rect.fromCenter(
          center: p(x, y + 0.1),
          width: 0.04 * w,
          height: 0.05 * h,
        ),
        0,
        pi,
        true,
        Paint()..color = metal,
      );
    } else {
      rrect(x - 0.015, y + 0.09, 0.03, 0.04, 0.005, metal);
    }
  }

  /// Une étagère en bois sur deux équerres, avec son ombre sur le mur.
  void shelf(double x, double y, double width) {
    rect(x + 0.01, y + 0.03, width - 0.01, 0.01, const Color(0x14000000));
    for (final bx in [x + 0.04, x + width - 0.06]) {
      canvas.drawPath(
        Path()
          ..moveTo(bx * w, (y + 0.025) * h)
          ..lineTo((bx + 0.02) * w, (y + 0.025) * h)
          ..lineTo(bx * w, (y + 0.07) * h)
          ..close(),
        Paint()..color = const Color(0xFF9C7248),
      );
    }
    rrect(x, y, width, 0.028, 0.004, const Color(0xFFC0915F));
    rect(x, y, width, 0.007, const Color(0xFFD7AE7E));
  }

  /// Une table : plateau, chant plus foncé, pieds, ombre au sol.
  void table(double x, double y, double width, {Color? cloth}) {
    shadowUnder(x, x + width, 0.93, 0.02);
    for (final lx in [x + 0.025, x + width - 0.045]) {
      rect(lx, y + 0.03, 0.02, 0.9 - y, const Color(0xFFA77A52));
    }
    rrect(x, y, width, 0.035, 0.004, const Color(0xFFB98B5E));
    rect(x, y + 0.027, width, 0.01, const Color(0xFF9C7248));
    if (cloth != null) {
      // Une nappe à carreaux qui retombe un peu.
      rect(x + 0.02, y - 0.002, width - 0.04, 0.05, cloth);
      for (var cx = x + 0.04; cx < x + width - 0.03; cx += 0.04) {
        rect(cx, y - 0.002, 0.02, 0.05, const Color(0x66FFFFFF));
      }
    }
  }

  void plant(double x, double bottom, double size) {
    // Les feuilles, puis le pot par-dessus.
    for (final (dx, dy, a) in const [
      (-0.6, -1.6, -0.5),
      (0.6, -1.6, 0.5),
      (0.0, -2.0, 0.0),
    ]) {
      canvas.save();
      canvas.translate((x + dx * size * 0.5) * w, (bottom + dy * size) * h);
      canvas.rotate(a);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: size * 0.55 * w,
          height: size * 1.4 * w,
        ),
        Paint()..color = const Color(0xFF5DAA4C),
      );
      canvas.restore();
    }
    canvas.drawPath(
      Path()
        ..moveTo((x - size * 0.5) * w, (bottom - size * 1.1) * h)
        ..lineTo((x + size * 0.5) * w, (bottom - size * 1.1) * h)
        ..lineTo((x + size * 0.38) * w, bottom * h)
        ..lineTo((x - size * 0.38) * w, bottom * h)
        ..close(),
      Paint()..color = const Color(0xFFE0855A),
    );
  }

  /// Un dessin d'enfant encadré : un soleil et une maison.
  void picture(Rect rect) {
    canvas.drawRect(rect, Paint()..color = const Color(0xFFC9A27A));
    final inner = rect.deflate(rect.width * 0.08);
    canvas.drawRect(inner, Paint()..color = const Color(0xFFFFFDF7));
    canvas.drawCircle(
      inner.topRight + Offset(-inner.width * 0.22, inner.height * 0.25),
      inner.width * 0.12,
      Paint()..color = const Color(0xFFFFD666),
    );
    final house = Rect.fromLTWH(
      inner.left + inner.width * 0.18,
      inner.top + inner.height * 0.5,
      inner.width * 0.4,
      inner.height * 0.38,
    );
    canvas.drawRect(house, Paint()..color = const Color(0xFFF28C8C));
    canvas.drawPath(
      Path()
        ..moveTo(house.left - house.width * 0.1, house.top)
        ..lineTo(house.center.dx, house.top - house.height * 0.6)
        ..lineTo(house.right + house.width * 0.1, house.top)
        ..close(),
      Paint()..color = const Color(0xFF4A90D9),
    );
  }

  void lampShade(double x, double y) {
    canvas.drawPath(
      Path()
        ..moveTo((x - 0.02) * w, y * h)
        ..lineTo((x + 0.02) * w, y * h)
        ..lineTo((x + 0.035) * w, (y + 0.035) * h)
        ..lineTo((x - 0.035) * w, (y + 0.035) * h)
        ..close(),
      Paint()..color = const Color(0xFFFFE7A3),
    );
  }

  void sun(double x, double y, double radius) {
    final rays = Paint()
      ..color = const Color(0x99FFD666)
      ..strokeWidth = w * 0.006
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      canvas.drawLine(
        p(x, y) + Offset(cos(a), sin(a)) * radius * 1.3 * w,
        p(x, y) + Offset(cos(a), sin(a)) * radius * 1.7 * w,
        rays,
      );
    }
    circle(x, y, radius, const Color(0xFFFFD666));
  }

  void cloud(double x, double y, double s) {
    const white = Color(0xEEFFFFFF);
    circle(x - s * 0.5, y + s * 0.1, s * 0.4, white);
    circle(x, y - s * 0.05, s * 0.55, white);
    circle(x + s * 0.55, y + s * 0.12, s * 0.38, white);
  }

  /// Des brins d'herbe, toujours aux mêmes places.
  void tufts() {
    final paint = Paint()
      ..color = const Color(0xFF6FAE55)
      ..strokeWidth = w * 0.003
      ..strokeCap = StrokeCap.round;
    final random = Random(7);
    for (var i = 0; i < 40; i++) {
      final x = random.nextDouble();
      final y = 0.52 + random.nextDouble() * 0.46;
      for (final dx in [-0.006, 0.0, 0.006]) {
        canvas.drawLine(p(x, y), p(x + dx, y - 0.025), paint);
      }
    }
  }

  void flower(double x, double y, Color color) {
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * pi / 5;
      circle(x + cos(a) * 0.009, y + sin(a) * 0.012, 0.007, color);
    }
    circle(x, y, 0.005, const Color(0xFFF5C33B));
  }

  /// Une guirlande de fanions colorés.
  void bunting(double from, double to, double y) {
    const colors = [
      Color(0xFFE5534B),
      Color(0xFFF5C33B),
      Color(0xFF6CC070),
      Color(0xFF4A90D9),
      Color(0xFF7E68C9),
    ];
    line(from, y, to, y, 0.002, const Color(0xFF8B6244));
    var i = 0;
    for (var x = from + 0.01; x < to - 0.02; x += 0.04, i++) {
      canvas.drawPath(
        Path()
          ..moveTo(x * w, y * h)
          ..lineTo((x + 0.03) * w, y * h)
          ..lineTo((x + 0.015) * w, (y + 0.06) * h)
          ..close(),
        Paint()..color = colors[i % colors.length],
      );
    }
  }
}
