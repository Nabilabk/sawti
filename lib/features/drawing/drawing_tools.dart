import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../data/repositories/child_repository.dart';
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

/// La toile : toujours blanche, comme une feuille (même en thème sombre).
const Color paperColor = Colors.white;

/// Côté le plus long de l'image enregistrée, en pixels.
const int savedImageSide = 720;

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

/// « J'ai fini » : enregistre [image] sur le téléphone puis en ligne,
/// donne 1 étoile, et dit bravo calmement (sans son ni animation).
/// Renvoie `true` si le dessin est enregistré.
Future<bool> finishDrawing(
  BuildContext context,
  WidgetRef ref, {
  required ui.Image image,
  required String kind,
  String page = '',
}) async {
  final repository = ref.read(drawingRepositoryProvider);
  final child = ref.read(selectedChildProvider);
  if (repository == null || child == null) return false;
  try {
    final encoded = await encodeDrawing(image);
    await repository.save(
      childId: child.id,
      bytes: encoded.bytes,
      mimeType: encoded.mimeType,
      kind: kind,
      page: page,
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('drawing.save_error'.tr())));
    }
    return false;
  }
  if (!context.mounted) return true;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.star_rounded, size: 64, color: Color(0xFFF2B233)),
      title: Text('drawing.saved_title'.tr(), textAlign: TextAlign.center),
      content: Text('drawing.saved_text'.tr(), textAlign: TextAlign.center),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(120, 56)),
          onPressed: () => Navigator.of(context).pop(),
          child: Text('drawing.ok'.tr()),
        ),
      ],
    ),
  );
  return true;
}
