import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../../core/pictogram_image.dart';
import '../../data/repositories/drawing_repository.dart';

/// Les 10 couleurs douces de « Je dessine », avec la clé de leur nom
/// (`drawing.colors.<clé>`, lu par TalkBack).
const List<(String, Color)> drawingPalette = [
  ('red', Color(0xFFE57373)),
  ('orange', Color(0xFFFFB74D)),
  ('yellow', Color(0xFFFFE082)),
  ('green', Color(0xFF81C784)),
  ('teal', Color(0xFF4DB6AC)),
  ('blue', Color(0xFF64B5F6)),
  ('purple', Color(0xFF9575CD)),
  ('pink', Color(0xFFF48FB1)),
  ('brown', Color(0xFFA1887F)),
  ('grey', Color(0xFF546E7A)),
];

/// Mode « Calme » : 5 couleurs seulement, plus douces.
const List<(String, Color)> calmPalette = [
  ('blue', Color(0xFF90CAF9)),
  ('green', Color(0xFFA5D6A7)),
  ('yellow', Color(0xFFFFECB3)),
  ('pink', Color(0xFFF8BBD0)),
  ('grey', Color(0xFF78909C)),
];

/// Couleurs de l'espace « Je dessine » (celles de l'accueil enfant).
abstract final class DrawingColors {
  static const Color ink = Color(0xFF2D3A45);
  static const Color muted = Color(0xFF5B6875);
  static const Color background = Color(0xFFFBF7F0);
  static const Color violet = Color(0xFF7E5BC2);
  static const Color violetDark = Color(0xFF5B3FA8);
  static const Color violetPale = Color(0xFFEDE4FA);
  static const Color violetLine = Color(0xFFD9CFE9);
  static const Color green = Color(0xFF3E9A5A);
  static const Color star = Color(0xFFF2B233);
}

/// Côté le plus long de l'image enregistrée, en pixels.
const int savedImageSide = 720;

/// Les cadres de « J'ai fini » : id (stocké), fond et bord.
const List<({String id, Color fill, Color edge})> drawingFrames = [
  (id: '', fill: Colors.white, edge: Colors.white),
  (id: 'or', fill: Color(0xFFFFE9A8), edge: Color(0xFFF2B233)),
  (id: 'bois', fill: Color(0xFFE9D3B4), edge: Color(0xFFA1887F)),
  (id: 'ciel', fill: Color(0xFFDCEBFA), edge: Color(0xFF64B5F6)),
  (id: 'fleurs', fill: Color(0xFFFBE1EA), edge: Color(0xFFF48FB1)),
];

({String id, Color fill, Color edge}) frameById(String id) =>
    drawingFrames.firstWhere((f) => f.id == id, orElse: () => drawingFrames[0]);

/// Un dessin dans son cadre (galeries et « J'ai fini »).
class FramedDrawing extends StatelessWidget {
  const FramedDrawing({
    super.key,
    required this.image,
    this.frame = '',
    this.padding = 8,
  });

  /// `data:image/...` ou image déjà en mémoire ([MemoryImage]).
  final Object image;
  final String frame;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final f = frameById(frame);
    final framed = f.id.isNotEmpty;
    final picture = switch (image) {
      final String data => PictogramImage(data),
      final ImageProvider provider => Image(image: provider),
      _ => const SizedBox.shrink(),
    };
    return Container(
      padding: EdgeInsets.all(framed ? padding : 0),
      decoration: BoxDecoration(
        color: f.fill,
        borderRadius: BorderRadius.circular(14),
        border: framed ? Border.all(color: f.edge, width: padding / 2) : null,
        boxShadow: const [
          BoxShadow(
            color: Color(0x292D3A45),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ColoredBox(color: Colors.white, child: picture),
      ),
    );
  }
}

/// Un grand rond de couleur à toucher (au moins 48 px).
class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.size = 48,
    this.child,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ring = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: size / 2 + 4,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? ring : ring.withValues(alpha: 0.15),
              width: selected ? 4 : 1.5,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Un crayon de la trousse : le choisi est levé (sans animation).
class Crayon extends StatelessWidget {
  const Crayon({
    super.key,
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 78,
          child: Align(
            alignment: selected ? Alignment.topCenter : Alignment.bottomCenter,
            child: CustomPaint(
              size: const Size(30, 66),
              painter: _CrayonPainter(color),
            ),
          ),
        ),
      ),
    );
  }
}

class _CrayonPainter extends CustomPainter {
  const _CrayonPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final tip = size.height * 0.3;
    canvas
      ..drawPath(
        Path()
          ..moveTo(size.width * 0.17, tip)
          ..lineTo(size.width / 2, 0)
          ..lineTo(size.width * 0.83, tip)
          ..close(),
        paint,
      )
      ..drawPath(
        Path()
          ..moveTo(size.width * 0.4, tip * 0.36)
          ..lineTo(size.width / 2, 0)
          ..lineTo(size.width * 0.6, tip * 0.36)
          ..close(),
        Paint()..color = const Color(0x8C2D3A45),
      )
      ..drawRRect(
        RRect.fromLTRBAndCorners(
          0,
          tip,
          size.width,
          size.height,
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
          bottomLeft: const Radius.circular(8),
          bottomRight: const Radius.circular(8),
        ),
        paint,
      )
      ..drawRect(
        Rect.fromLTWH(0, size.height - 10, size.width, 10),
        Paint()..color = const Color(0x1A000000),
      );
  }

  @override
  bool shouldRepaint(_CrayonPainter old) => old.color != color;
}

/// Un bouton rond blanc de la barre du haut (au moins 48 px).
class RoundToolButton extends StatelessWidget {
  const RoundToolButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      iconSize: 26,
      style: IconButton.styleFrom(
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        minimumSize: const Size(48, 48),
        elevation: 1,
        shadowColor: DrawingColors.violet.withValues(alpha: 0.3),
      ),
      icon: Icon(icon),
    );
  }
}

/// Le grand bouton vert « J'ai fini ».
class DoneButton extends StatelessWidget {
  const DoneButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: DrawingColors.green,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      icon: const Icon(Icons.check_rounded),
      label: Text('drawing.done'.tr()),
    );
  }
}

/// Confirmation par une image (« Tout effacer ? ») : une grande icône et
/// deux grands boutons ✓ / ✗, sans phrase à lire. Renvoie `true` pour ✓.
Future<bool> confirmWithPicture(
  BuildContext context, {
  required IconData icon,
  required String semanticLabel,
}) async {
  final colors = Theme.of(context).colorScheme;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => Dialog(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: semanticLabel,
              child: Icon(icon, size: 96, color: colors.error),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _BigChoice(
                  icon: Icons.close_rounded,
                  label: 'drawing.no'.tr(),
                  color: colors.surfaceContainerHighest,
                  foreground: colors.onSurface,
                  onTap: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 24),
                _BigChoice(
                  icon: Icons.check_rounded,
                  label: 'drawing.yes'.tr(),
                  color: const Color(0xFF81C784),
                  foreground: Colors.white,
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return result == true;
}

class _BigChoice extends StatelessWidget {
  const _BigChoice({
    required this.icon,
    required this.label,
    required this.color,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: color,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 80,
            child: Icon(icon, size: 48, color: foreground),
          ),
        ),
      ),
    );
  }
}

/// Une image prête à enregistrer : PNG, ou JPEG si le PNG est trop lourd.
typedef EncodedDrawing = ({Uint8List bytes, String mimeType});

/// Réduit [image] à [savedImageSide] pixels au plus et l'encode ; reste
/// sous [DrawingRepository.maxImageBytes].
Future<EncodedDrawing> encodeDrawing(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('Image illisible.');
  final png = data.buffer.asUint8List();
  final side = math.max(image.width, image.height);
  if (png.length <= DrawingRepository.maxImageBytes && side <= savedImageSide) {
    return (bytes: png, mimeType: 'image/png');
  }
  var decoded = img.decodePng(png)!;
  if (side > savedImageSide) {
    decoded = image.width >= image.height
        ? img.copyResize(decoded, width: savedImageSide)
        : img.copyResize(decoded, height: savedImageSide);
  }
  final smaller = Uint8List.fromList(img.encodePng(decoded));
  if (smaller.length <= DrawingRepository.maxImageBytes) {
    return (bytes: smaller, mimeType: 'image/png');
  }
  for (final quality in [85, 70, 55]) {
    final jpg = Uint8List.fromList(img.encodeJpg(decoded, quality: quality));
    if (jpg.length <= DrawingRepository.maxImageBytes) {
      return (bytes: jpg, mimeType: 'image/jpeg');
    }
  }
  throw ArgumentError('Dessin trop lourd.');
}
