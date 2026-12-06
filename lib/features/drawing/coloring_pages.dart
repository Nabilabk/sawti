import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Taille des pages à colorier, en pixels (carrées).
const int coloringSize = 800;

/// Épaisseur des contours : assez large pour qu'une zone soit bien fermée
/// et que les petits doigts ne débordent pas.
const double coloringLine = 10;

/// Une zone de « Avec les numéros » : un point au milieu de la zone (sur
/// la page de [coloringSize] px) et le numéro de sa couleur (1 = la
/// première couleur de la légende).
typedef ColoringZone = ({double x, double y, int n});

/// Le thème d'une page, pour les filtres du choix des pages.
enum ColoringTheme { animals, home, nature }

/// Une page à colorier : des contours noirs fermés, dessinés en code
/// (aucune image à télécharger ni licence à vérifier). Son nom est
/// `drawing.pages.<id>`.
class ColoringPage {
  const ColoringPage(
    this.id,
    this.draw, {
    required this.theme,
    this.legend = const [],
    this.zones = const [],
  });

  final String id;

  /// Animaux, maison ou nature (filtres du choix des pages).
  final ColoringTheme theme;

  /// Dessine les contours sur une toile de [coloringSize] × [coloringSize].
  final void Function(Canvas canvas, Paint line) draw;

  /// « Comme le modèle » : la couleur de chaque numéro (1, 2, 3…).
  final List<Color> legend;

  /// Les zones de la page et le numéro de leur couleur dans le modèle.
  final List<ColoringZone> zones;

  /// La couleur du numéro [n] (à partir de 1).
  Color colorOf(int n) => legend[(n - 1).clamp(0, legend.length - 1)];
}

const List<ColoringPage> coloringPages = [
  ColoringPage(
    'maison',
    _house,
    theme: ColoringTheme.home,
    legend: [
      Color(0xFFE57373),
      Color(0xFFFFE082),
      Color(0xFFA1887F),
      Color(0xFFFFB74D),
      Color(0xFF64B5F6),
      Color(0xFF81C784),
    ],
    zones: [
      (x: 380, y: 320, n: 1),
      (x: 260, y: 600, n: 2),
      (x: 360, y: 620, n: 3),
      (x: 650, y: 150, n: 4),
      (x: 250, y: 450, n: 5),
      (x: 480, y: 450, n: 5),
      (x: 400, y: 750, n: 6),
    ],
  ),
  ColoringPage(
    'voiture',
    _car,
    theme: ColoringTheme.home,
    legend: [
      Color(0xFFE57373),
      Color(0xFF64B5F6),
      Color(0xFF546E7A),
      Color(0xFFFFE082),
      Color(0xFFDCEBFA),
    ],
    zones: [
      (x: 160, y: 480, n: 1),
      (x: 410, y: 340, n: 1),
      (x: 350, y: 360, n: 2),
      (x: 460, y: 360, n: 2),
      (x: 260, y: 615, n: 3),
      (x: 540, y: 615, n: 3),
      (x: 645, y: 450, n: 4),
      (x: 400, y: 150, n: 5),
    ],
  ),
  ColoringPage(
    'chat',
    _cat,
    theme: ColoringTheme.animals,
    legend: [
      Color(0xFFFFB74D),
      Color(0xFFF48FB1),
      Color(0xFFA1887F),
      Color(0xFF64B5F6),
      Color(0xFF81C784),
    ],
    zones: [
      (x: 330, y: 244, n: 1),
      (x: 500, y: 584, n: 1),
      (x: 245, y: 194, n: 2),
      (x: 416, y: 194, n: 2),
      (x: 330, y: 371, n: 2),
      (x: 652, y: 518, n: 3),
      (x: 660, y: 670, n: 4),
      (x: 120, y: 744, n: 5),
    ],
  ),
  ColoringPage(
    'poisson',
    _fish,
    theme: ColoringTheme.animals,
    legend: [
      Color(0xFF64B5F6),
      Color(0xFFFFB74D),
      Color(0xFFFFE082),
      Color(0xFFDCEBFA),
    ],
    zones: [
      (x: 450, y: 400, n: 1),
      (x: 680, y: 400, n: 2),
      (x: 420, y: 220, n: 3),
      (x: 400, y: 760, n: 4),
    ],
  ),
  ColoringPage(
    'fleur',
    _flower,
    theme: ColoringTheme.nature,
    legend: [
      Color(0xFFFFE082),
      Color(0xFFF48FB1),
      Color(0xFF81C784),
      Color(0xFFA1887F),
    ],
    zones: [
      (x: 400, y: 280, n: 1),
      (x: 540, y: 280, n: 2),
      (x: 470, y: 401, n: 2),
      (x: 330, y: 401, n: 2),
      (x: 260, y: 280, n: 2),
      (x: 330, y: 159, n: 2),
      (x: 470, y: 159, n: 2),
      (x: 400, y: 450, n: 3),
      (x: 310, y: 482, n: 3),
      (x: 490, y: 532, n: 3),
      (x: 400, y: 680, n: 4),
    ],
  ),
  ColoringPage(
    'arbre',
    _tree,
    theme: ColoringTheme.nature,
    legend: [
      Color(0xFF81C784),
      Color(0xFFE57373),
      Color(0xFFA1887F),
      Color(0xFFDCEBFA),
    ],
    zones: [
      (x: 400, y: 150, n: 1),
      (x: 200, y: 400, n: 1),
      (x: 600, y: 400, n: 1),
      (x: 330, y: 220, n: 2),
      (x: 470, y: 190, n: 2),
      (x: 250, y: 390, n: 2),
      (x: 540, y: 400, n: 2),
      (x: 410, y: 330, n: 2),
      (x: 400, y: 650, n: 3),
      (x: 400, y: 760, n: 1),
      (x: 100, y: 100, n: 4),
    ],
  ),
  ColoringPage(
    'soleil',
    _sun,
    theme: ColoringTheme.nature,
    legend: [
      Color(0xFFFFE082),
      Color(0xFFFFB74D),
      Color(0xFFB0BEC5),
      Color(0xFFDCEBFA),
    ],
    zones: [
      (x: 300, y: 230, n: 1),
      (x: 460, y: 300, n: 2),
      (x: 413, y: 413, n: 2),
      (x: 300, y: 460, n: 2),
      (x: 187, y: 413, n: 2),
      (x: 140, y: 300, n: 2),
      (x: 187, y: 187, n: 2),
      (x: 300, y: 140, n: 2),
      (x: 413, y: 187, n: 2),
      (x: 610, y: 470, n: 3),
      (x: 650, y: 150, n: 4),
    ],
  ),
  ColoringPage(
    'bateau',
    _boat,
    theme: ColoringTheme.home,
    legend: [
      Color(0xFFE57373),
      Color(0xFFFFE082),
      Color(0xFFA1887F),
      Color(0xFFF48FB1),
      Color(0xFFFFB74D),
      Color(0xFF64B5F6),
    ],
    zones: [
      (x: 400, y: 570, n: 1),
      (x: 480, y: 450, n: 2),
      (x: 340, y: 450, n: 2),
      (x: 400, y: 400, n: 3),
      (x: 430, y: 170, n: 4),
      (x: 130, y: 130, n: 5),
      (x: 400, y: 700, n: 6),
    ],
  ),
  ColoringPage(
    'papillon',
    _butterfly,
    theme: ColoringTheme.animals,
    legend: [
      Color(0xFF9575CD),
      Color(0xFFF48FB1),
      Color(0xFFFFE082),
      Color(0xFF546E7A),
    ],
    zones: [
      (x: 200, y: 250, n: 1),
      (x: 600, y: 250, n: 1),
      (x: 240, y: 540, n: 2),
      (x: 560, y: 540, n: 2),
      (x: 260, y: 290, n: 3),
      (x: 540, y: 290, n: 3),
      (x: 290, y: 500, n: 3),
      (x: 510, y: 500, n: 3),
      (x: 400, y: 450, n: 4),
    ],
  ),
  ColoringPage(
    'tortue',
    _turtle,
    theme: ColoringTheme.animals,
    legend: [
      Color(0xFF4DB6AC),
      Color(0xFF81C784),
      Color(0xFFA1887F),
      Color(0xFFC5E1A5),
    ],
    zones: [
      (x: 400, y: 385, n: 1),
      (x: 400, y: 290, n: 2),
      (x: 300, y: 330, n: 2),
      (x: 500, y: 330, n: 2),
      (x: 400, y: 465, n: 3),
      (x: 650, y: 450, n: 4),
      (x: 257, y: 540, n: 4),
      (x: 542, y: 540, n: 4),
    ],
  ),
];

ColoringPage? coloringPageById(String id) {
  for (final page in coloringPages) {
    if (page.id == id) return page;
  }
  return null;
}

Paint coloringPaint({bool antiAlias = false}) => Paint()
  ..color = Colors.black
  ..style = PaintingStyle.stroke
  ..strokeWidth = coloringLine
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  // Sans anticrénelage : pas de pixels gris le long des traits, le
  // remplissage va jusqu'au contour.
  ..isAntiAlias = antiAlias;

/// La page en image (fond blanc, contours noirs), prête à colorier.
Future<ui.Image> renderColoringPage(ColoringPage page) {
  final recorder = ui.PictureRecorder();
  const side = coloringSize * 1.0;
  final canvas = Canvas(recorder)
    ..drawRect(
      const Rect.fromLTWH(0, 0, side, side),
      Paint()..color = Colors.white,
    );
  final line = coloringPaint();
  page.draw(canvas, line);
  canvas.drawRect(const Rect.fromLTWH(6, 6, side - 12, side - 12), line);
  return recorder.endRecording().toImage(coloringSize, coloringSize);
}

/// Miniature d'une page (pour le choix des pages).
class ColoringThumbnailPainter extends CustomPainter {
  const ColoringThumbnailPainter(this.page);

  final ColoringPage page;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / coloringSize;
    canvas
      ..save()
      ..scale(scale);
    page.draw(canvas, coloringPaint(antiAlias: true));
    canvas.restore();
  }

  @override
  bool shouldRepaint(ColoringThumbnailPainter old) => old.page != page;
}

/// Remplit la zone qui contient le pixel ([x], [y]) avec [color] (image
/// RGBA de [width] × [height]). Les contours (pixels sombres) arrêtent le
/// remplissage. Renvoie `false` si rien ne change (appui sur un contour,
/// ou zone déjà de cette couleur).
bool floodFill(
  Uint8List pixels,
  int width,
  int height,
  int x,
  int y,
  Color color,
) {
  if (x < 0 || y < 0 || x >= width || y >= height) return false;
  int at(int px, int py) => (py * width + px) * 4;
  final seed = at(x, y);
  final tr = pixels[seed], tg = pixels[seed + 1], tb = pixels[seed + 2];
  // Un contour noir : on ne le colorie pas.
  if (tr + tg + tb < 150) return false;
  final fr = (color.r * 255).round(),
      fg = (color.g * 255).round(),
      fb = (color.b * 255).round();
  if (tr == fr && tg == fg && tb == fb) return false;

  const tolerance = 12;
  bool matches(int i) =>
      (pixels[i] - tr).abs() <= tolerance &&
      (pixels[i + 1] - tg).abs() <= tolerance &&
      (pixels[i + 2] - tb).abs() <= tolerance;

  final stack = <int>[x, y];
  while (stack.isNotEmpty) {
    final cy = stack.removeLast();
    final cx = stack.removeLast();
    if (!matches(at(cx, cy))) continue;
    var left = cx;
    while (left > 0 && matches(at(left - 1, cy))) {
      left--;
    }
    var right = cx;
    while (right < width - 1 && matches(at(right + 1, cy))) {
      right++;
    }
    for (var i = left; i <= right; i++) {
      final k = at(i, cy);
      pixels[k] = fr;
      pixels[k + 1] = fg;
      pixels[k + 2] = fb;
      pixels[k + 3] = 255;
    }
    for (final ny in [cy - 1, cy + 1]) {
      if (ny < 0 || ny >= height) continue;
      var inRun = false;
      for (var i = left; i <= right; i++) {
        final open = matches(at(i, ny));
        if (open && !inRun) stack.addAll([i, ny]);
        inRun = open;
      }
    }
  }
  return true;
}

/// La zone qui contient le pixel ([x], [y]) sur la page vierge [blank] :
/// 1 pour chaque pixel de la zone, 0 ailleurs. `null` sur un contour.
/// Le crayon et la gomme restent dans cette zone : ils ne débordent pas.
Uint8List? zoneMask(Uint8List blank, int width, int height, int x, int y) {
  if (x < 0 || y < 0 || x >= width || y >= height) return null;
  bool light(int px, int py) {
    final i = (py * width + px) * 4;
    return blank[i] + blank[i + 1] + blank[i + 2] >= 150;
  }

  if (!light(x, y)) return null;
  final mask = Uint8List(width * height);
  bool open(int px, int py) => mask[py * width + px] == 0 && light(px, py);
  final stack = <int>[x, y];
  while (stack.isNotEmpty) {
    final cy = stack.removeLast();
    final cx = stack.removeLast();
    if (!open(cx, cy)) continue;
    var left = cx;
    while (left > 0 && open(left - 1, cy)) {
      left--;
    }
    var right = cx;
    while (right < width - 1 && open(right + 1, cy)) {
      right++;
    }
    for (var i = left; i <= right; i++) {
      mask[cy * width + i] = 1;
    }
    for (final ny in [cy - 1, cy + 1]) {
      if (ny < 0 || ny >= height) continue;
      var inRun = false;
      for (var i = left; i <= right; i++) {
        final isOpen = open(i, ny);
        if (isOpen && !inRun) stack.addAll([i, ny]);
        inRun = isOpen;
      }
    }
  }
  return mask;
}

/// Colorie au crayon : des ronds de [radius] pixels le long de [points]
/// (coordonnées de la page), seulement dans la zone [mask].
void paintStroke(
  Uint8List pixels,
  Uint8List mask,
  int width,
  int height,
  List<Offset> points,
  double radius,
  Color color,
) {
  if (points.isEmpty) return;
  final r = (color.r * 255).round(),
      g = (color.g * 255).round(),
      b = (color.b * 255).round();
  final rr = radius.ceil();

  void stamp(Offset center) {
    final cx = center.dx.round(), cy = center.dy.round();
    for (var dy = -rr; dy <= rr; dy++) {
      final y = cy + dy;
      if (y < 0 || y >= height) continue;
      final span = math.sqrt(math.max(0, radius * radius - dy * dy)).floor();
      for (
        var x = math.max(0, cx - span);
        x <= math.min(width - 1, cx + span);
        x++
      ) {
        final m = y * width + x;
        if (mask[m] == 0) continue;
        final i = m * 4;
        pixels[i] = r;
        pixels[i + 1] = g;
        pixels[i + 2] = b;
        pixels[i + 3] = 255;
      }
    }
  }

  stamp(points.first);
  for (var k = 1; k < points.length; k++) {
    final from = points[k - 1], to = points[k];
    final steps = math.max(1, ((to - from).distance / (radius / 2)).ceil());
    for (var s = 1; s <= steps; s++) {
      stamp(Offset.lerp(from, to, s / steps)!);
    }
  }
}

/// La gomme : la zone [mask] redevient comme sur la page vierge [blank].
void eraseZone(Uint8List pixels, Uint8List blank, Uint8List mask) {
  for (var m = 0; m < mask.length; m++) {
    if (mask[m] == 0) continue;
    final i = m * 4;
    pixels[i] = blank[i];
    pixels[i + 1] = blank[i + 1];
    pixels[i + 2] = blank[i + 2];
    pixels[i + 3] = blank[i + 3];
  }
}

/// La zone [mask] en image (opaque dans la zone, transparente ailleurs),
/// pour montrer le trait du crayon sans déborder pendant qu'on colorie.
Future<ui.Image> maskImage(Uint8List mask, int width, int height) {
  final rgba = Uint8List(width * height * 4);
  for (var m = 0; m < mask.length; m++) {
    if (mask[m] != 0) rgba[m * 4 + 3] = 255;
  }
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    rgba,
    width,
    height,
    ui.PixelFormat.rgba8888,
    completer.complete,
  );
  return completer.future;
}

/// Le modèle en couleur : chaque zone remplie avec la couleur de son
/// numéro, à partir de la page vierge [blank] (non modifiée).
Uint8List modelPixels(ColoringPage page, Uint8List blank) {
  final pixels = Uint8List.fromList(blank);
  for (final zone in page.zones) {
    floodFill(
      pixels,
      coloringSize,
      coloringSize,
      zone.x.round(),
      zone.y.round(),
      page.colorOf(zone.n),
    );
  }
  return pixels;
}

// ------------------------------------------------------------- les pages

Path _polygon(List<Offset> points) => Path()..addPolygon(points, true);

void _house(Canvas c, Paint p) {
  c
    ..drawLine(const Offset(0, 700), const Offset(800, 700), p)
    ..drawCircle(const Offset(650, 150), 60, p)
    ..drawRect(const Rect.fromLTRB(470, 220, 520, 330), p)
    ..drawRect(const Rect.fromLTRB(200, 380, 560, 700), p)
    ..drawPath(
      _polygon(const [Offset(160, 380), Offset(380, 200), Offset(600, 380)]),
      p,
    )
    ..drawRect(const Rect.fromLTRB(330, 540, 430, 700), p)
    ..drawCircle(const Offset(410, 625), 8, p);
  for (final left in [230.0, 460.0]) {
    final window = Rect.fromLTWH(left, 430, 80, 80);
    c
      ..drawRect(window, p)
      ..drawLine(window.topCenter, window.bottomCenter, p)
      ..drawLine(window.centerLeft, window.centerRight, p);
  }
}

void _car(Canvas c, Paint p) {
  c
    ..drawLine(const Offset(0, 640), const Offset(800, 640), p)
    ..drawPath(
      _polygon(const [
        Offset(230, 400),
        Offset(300, 280),
        Offset(520, 280),
        Offset(590, 400),
      ]),
      p,
    )
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(120, 400, 680, 560),
        const Radius.circular(40),
      ),
      p,
    )
    ..drawPath(
      _polygon(const [
        Offset(262, 392),
        Offset(314, 300),
        Offset(398, 300),
        Offset(398, 392),
      ]),
      p,
    )
    ..drawPath(
      _polygon(const [
        Offset(422, 392),
        Offset(422, 300),
        Offset(506, 300),
        Offset(558, 392),
      ]),
      p,
    )
    ..drawCircle(const Offset(645, 450), 18, p);
  for (final x in [260.0, 540.0]) {
    c
      ..drawCircle(Offset(x, 560), 70, p)
      ..drawCircle(Offset(x, 560), 25, p);
  }
}

/// Une forme pleine : blanche dedans, puis son contour. Elle cache les
/// traits des formes dessinées avant elle (la tête devant le corps…), ce
/// qui donne de grandes zones simples.
void _shape(Canvas c, Paint p, Path path) {
  c
    ..drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = p.isAntiAlias,
    )
    ..drawPath(path, p);
}

/// Le chat assis sur l'herbe, avec sa pelote de laine.
void _cat(Canvas c, Paint p) {
  _shape(
    c,
    p,
    Path()
      ..moveTo(-20, 650)
      ..quadraticBezierTo(400, 580, 820, 650)
      ..lineTo(820, 820)
      ..lineTo(-20, 820)
      ..close(),
  );
  _shape(
    c,
    p,
    Path()
      ..moveTo(536, 584)
      ..cubicTo(660, 600, 720, 500, 680, 400)
      ..cubicTo(668, 372, 636, 380, 644, 408)
      ..cubicTo(668, 480, 636, 540, 524, 536)
      ..close(),
  );
  _shape(
    c,
    p,
    Path()..addOval(
      Rect.fromCenter(center: const Offset(430, 540), width: 320, height: 232),
    ),
  );
  c.drawPath(
    Path()
      ..moveTo(592, 684)
      ..quadraticBezierTo(540, 730, 490, 696),
    p,
  );
  _shape(
    c,
    p,
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(660, 670), radius: 68)),
  );
  _shape(
    c,
    p,
    _polygon(const [Offset(224, 256), Offset(208, 124), Offset(304, 200)]),
  );
  _shape(
    c,
    p,
    _polygon(const [Offset(356, 196), Offset(444, 128), Offset(448, 256)]),
  );
  _shape(
    c,
    p,
    Path()
      ..addOval(Rect.fromCircle(center: const Offset(330, 330), radius: 132)),
  );
  final eye = Paint()
    ..color = Colors.black
    ..isAntiAlias = p.isAntiAlias;
  c
    ..drawCircle(const Offset(280, 316), 16, eye)
    ..drawCircle(const Offset(380, 316), 16, eye);
  _shape(
    c,
    p,
    _polygon(const [Offset(306, 360), Offset(354, 360), Offset(330, 392)]),
  );
  c
    ..drawPath(
      Path()
        ..moveTo(330, 392)
        ..quadraticBezierTo(316, 412, 296, 404)
        ..moveTo(330, 392)
        ..quadraticBezierTo(344, 412, 364, 404),
      p,
    )
    ..drawLine(const Offset(240, 364), const Offset(180, 352), p)
    ..drawLine(const Offset(240, 384), const Offset(184, 396), p)
    ..drawLine(const Offset(420, 364), const Offset(480, 352), p)
    ..drawLine(const Offset(420, 384), const Offset(476, 396), p);
}

void _fish(Canvas c, Paint p) {
  final waves = Path()..moveTo(0, 700);
  for (var x = 0.0; x < 800; x += 80) {
    waves.quadraticBezierTo(x + 40, 660, x + 80, 700);
  }
  c
    ..drawPath(waves, p)
    ..drawPath(
      _polygon(const [Offset(560, 400), Offset(720, 270), Offset(720, 530)]),
      p,
    )
    ..drawPath(
      _polygon(const [Offset(350, 262), Offset(420, 160), Offset(480, 270)]),
      p,
    )
    ..drawOval(const Rect.fromLTRB(170, 250, 590, 550), p)
    ..drawCircle(const Offset(280, 370), 26, p)
    ..drawCircle(const Offset(280, 370), 8, p)
    ..drawPath(
      Path()
        ..moveTo(340, 315)
        ..quadraticBezierTo(390, 400, 340, 485),
      p,
    )
    ..drawCircle(const Offset(140, 210), 22, p)
    ..drawCircle(const Offset(110, 140), 15, p)
    ..drawCircle(const Offset(160, 80), 11, p);
}

void _flower(Canvas c, Paint p) {
  c
    ..drawRect(const Rect.fromLTRB(385, 390, 415, 600), p)
    ..drawOval(const Rect.fromLTRB(240, 450, 385, 515), p)
    ..drawOval(const Rect.fromLTRB(415, 500, 560, 565), p)
    ..drawPath(
      _polygon(const [
        Offset(290, 600),
        Offset(510, 600),
        Offset(470, 740),
        Offset(330, 740),
      ]),
      p,
    );
  for (var i = 0; i < 6; i++) {
    final angle = i * math.pi / 3;
    c.drawCircle(
      Offset(400 + 105 * math.cos(angle), 280 + 105 * math.sin(angle)),
      58,
      p,
    );
  }
  c.drawCircle(const Offset(400, 280), 60, p);
}

void _tree(Canvas c, Paint p) {
  c
    ..drawLine(const Offset(0, 720), const Offset(800, 720), p)
    ..drawRect(const Rect.fromLTRB(360, 450, 440, 720), p)
    ..drawCircle(const Offset(400, 260), 150, p)
    ..drawCircle(const Offset(270, 380), 110, p)
    ..drawCircle(const Offset(530, 380), 110, p);
  for (final apple in const [
    Offset(330, 220),
    Offset(470, 190),
    Offset(250, 390),
    Offset(540, 400),
    Offset(410, 330),
  ]) {
    c.drawCircle(apple, 24, p);
  }
}

void _sun(Canvas c, Paint p) {
  const center = Offset(300, 300);
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4;
    Offset at(double angle, double r) =>
        center + Offset(r * math.cos(angle), r * math.sin(angle));
    c.drawPath(_polygon([at(a - 0.2, 128), at(a, 205), at(a + 0.2, 128)]), p);
  }
  c
    ..drawCircle(center, 115, p)
    ..drawCircle(const Offset(260, 280), 14, p)
    ..drawCircle(const Offset(340, 280), 14, p)
    ..drawPath(
      Path()
        ..moveTo(250, 340)
        ..quadraticBezierTo(300, 380, 350, 340),
      p,
    );
  for (final (x, y, r) in const [
    (520.0, 560.0, 80.0),
    (610.0, 530.0, 95.0),
    (700.0, 575.0, 70.0),
    (580.0, 610.0, 70.0),
  ]) {
    c.drawCircle(Offset(x, y), r, p);
  }
}

void _boat(Canvas c, Paint p) {
  final waves = Path()..moveTo(0, 620);
  for (var x = 0.0; x < 800; x += 95) {
    waves.quadraticBezierTo(x + 47, 580, x + 95, 620);
  }
  c
    ..drawPath(waves, p)
    ..drawCircle(const Offset(130, 130), 60, p)
    ..drawRect(const Rect.fromLTRB(390, 190, 410, 520), p)
    ..drawPath(
      _polygon(const [Offset(415, 220), Offset(415, 500), Offset(610, 500)]),
      p,
    )
    ..drawPath(
      _polygon(const [Offset(385, 260), Offset(385, 500), Offset(230, 500)]),
      p,
    )
    ..drawPath(
      _polygon(const [Offset(410, 190), Offset(410, 140), Offset(480, 165)]),
      p,
    )
    ..drawPath(
      _polygon(const [
        Offset(190, 520),
        Offset(610, 520),
        Offset(545, 615),
        Offset(255, 615),
      ]),
      p,
    );
}

void _butterfly(Canvas c, Paint p) {
  c
    ..drawOval(const Rect.fromLTRB(140, 170, 390, 420), p)
    ..drawOval(const Rect.fromLTRB(410, 170, 660, 420), p)
    ..drawOval(const Rect.fromLTRB(190, 400, 390, 590), p)
    ..drawOval(const Rect.fromLTRB(410, 400, 610, 590), p)
    ..drawOval(const Rect.fromLTRB(375, 250, 425, 570), p)
    ..drawCircle(const Offset(400, 222), 32, p)
    ..drawLine(const Offset(388, 194), const Offset(335, 115), p)
    ..drawLine(const Offset(412, 194), const Offset(465, 115), p)
    ..drawCircle(const Offset(330, 105), 14, p)
    ..drawCircle(const Offset(470, 105), 14, p);
  for (final spot in const [
    Offset(260, 290),
    Offset(540, 290),
    Offset(290, 500),
    Offset(510, 500),
  ]) {
    c.drawCircle(spot, 38, p);
  }
}

void _turtle(Canvas c, Paint p) {
  c
    ..drawLine(const Offset(0, 590), const Offset(800, 590), p)
    ..drawOval(const Rect.fromLTRB(215, 470, 300, 585), p)
    ..drawOval(const Rect.fromLTRB(500, 470, 585, 585), p)
    ..drawPath(
      _polygon(const [Offset(190, 455), Offset(120, 480), Offset(190, 478)]),
      p,
    )
    ..drawCircle(const Offset(660, 430), 62, p)
    ..drawCircle(const Offset(680, 412), 11, p)
    ..drawPath(
      Path()
        ..moveTo(180, 480)
        ..arcTo(
          Rect.fromCircle(center: const Offset(400, 480), radius: 220),
          math.pi,
          math.pi,
          false,
        )
        ..close(),
      p,
    );
  final hexagon = [
    for (var i = 0; i < 6; i++)
      Offset(
        400 + 80 * math.cos(i * math.pi / 3),
        385 + 80 * math.sin(i * math.pi / 3),
      ),
  ];
  c.drawPath(_polygon(hexagon), p);
  // Des coins de l'hexagone jusqu'au bord de la carapace (cercle de rayon
  // 220 centré en (400, 480)) : la carapace est découpée en zones.
  const start = Offset(400, 385);
  const shellCenter = Offset(400, 480);
  final v = start - shellCenter;
  for (final corner in [hexagon[0], hexagon[3], hexagon[4], hexagon[5]]) {
    final d = (corner - start) / (corner - start).distance;
    final dot = v.dx * d.dx + v.dy * d.dy;
    final t = -dot + math.sqrt(dot * dot - v.distanceSquared + 220 * 220);
    c.drawLine(corner, start + d * t, p);
  }
}
