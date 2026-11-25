import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image/image.dart' as img;

/// Côté, en pixels, de la photo de profil enregistrée.
const int avatarPhotoSize = 400;

/// Recadrage de la photo de profil dans un cercle : on la déplace et on
/// l'agrandit (deux doigts, ou molette sur ordinateur), puis « Valider ».
/// Renvoie la photo en `data:image/jpeg;base64,...` (400 × 400 px), ou
/// `null` si annulé.
Future<String?> showPhotoCropDialog(BuildContext context, Uint8List bytes) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PhotoCropDialog(bytes: bytes),
  );
}

class _PhotoCropDialog extends StatefulWidget {
  const _PhotoCropDialog({required this.bytes});

  final Uint8List bytes;

  @override
  State<_PhotoCropDialog> createState() => _PhotoCropDialogState();
}

class _PhotoCropDialogState extends State<_PhotoCropDialog> {
  /// Côté de la zone de recadrage à l'écran.
  static const double _view = 280;

  final _boundary = GlobalKey();
  bool _saving = false;
  bool _error = false;

  /// Photographie la zone visible, la réduit à 400 px et la compresse en
  /// JPEG.
  Future<void> _validate() async {
    setState(() {
      _saving = true;
      _error = false;
    });
    try {
      final boundary =
          _boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: avatarPhotoSize / _view);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      final width = image.width;
      final height = image.height;
      image.dispose();
      if (data == null) throw StateError('Image vide');

      final rgba = img.Image.fromBytes(
        width: width,
        height: height,
        bytes: data.buffer,
        numChannels: 4,
        order: img.ChannelOrder.rgba,
      );
      final jpeg = img.encodeJpg(rgba, quality: 75);
      if (!mounted) return;
      Navigator.of(context).pop('data:image/jpeg;base64,${base64Encode(jpeg)}');
    } catch (error) {
      debugPrint('Recadrage impossible : $error');
      if (mounted) {
        setState(() {
          _saving = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text('profile.crop_title'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: _view,
            height: _view,
            child: Stack(
              children: [
                // Ce qui est enregistré : la zone carrée (affichée ensuite
                // dans un cercle partout dans l'app).
                RepaintBoundary(
                  key: _boundary,
                  child: ColoredBox(
                    color: Colors.white,
                    child: ClipRect(
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        child: SizedBox(
                          width: _view,
                          height: _view,
                          child: Image.memory(widget.bytes, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                ),
                // Le cercle : ce qui sera visible sur l'avatar.
                const IgnorePointer(
                  child: CustomPaint(
                    size: Size.square(_view),
                    painter: _CircleMaskPainter(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'profile.crop_hint'.tr(),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          if (_error) ...[
            const SizedBox(height: 8),
            Text(
              'parent.photoError'.tr(),
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: _saving ? null : _validate,
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('profile.crop_ok'.tr()),
        ),
      ],
    );
  }
}

/// Assombrit tout ce qui est hors du cercle, et trace le bord du cercle.
class _CircleMaskPainter extends CustomPainter {
  const _CircleMaskPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final circle = Path()..addOval(rect.deflate(2));
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(rect), circle),
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );
    canvas.drawPath(
      circle,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_CircleMaskPainter old) => false;
}
