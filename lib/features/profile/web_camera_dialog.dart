import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// Prise de photo avec la webcam (web sur ordinateur, où image_picker
/// ouvre seulement l'explorateur de fichiers). Aperçu en direct, puis
/// « Prendre la photo ». Renvoie l'image, ou `null` si annulé.
Future<Uint8List?> showWebCameraDialog(BuildContext context) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _WebCameraDialog(),
  );
}

class _WebCameraDialog extends StatefulWidget {
  const _WebCameraDialog();

  @override
  State<_WebCameraDialog> createState() => _WebCameraDialogState();
}

class _WebCameraDialogState extends State<_WebCameraDialog> {
  CameraController? _controller;
  bool _error = false;
  bool _taking = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  /// Ouvre la caméra de face (celle de l'écran) si elle existe. Le
  /// navigateur demande d'abord l'autorisation au parent.
  Future<void> _open() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('Aucune caméra');
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (error) {
      debugPrint('Caméra impossible : $error');
      if (mounted) setState(() => _error = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    final controller = _controller;
    if (controller == null || _taking) return;
    setState(() => _taking = true);
    try {
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      Navigator.of(context).pop(bytes);
    } catch (error) {
      debugPrint('Photo impossible : $error');
      if (mounted) {
        setState(() {
          _taking = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final Widget preview;
    if (_error) {
      preview = Text(
        'profile.camera_error'.tr(),
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      );
    } else if (controller == null) {
      preview = const Center(child: CircularProgressIndicator());
    } else {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: CameraPreview(controller),
        ),
      );
    }

    return AlertDialog(
      title: Text('profile.camera_title'.tr()),
      content: SizedBox(width: 360, height: 270, child: Center(child: preview)),
      actions: [
        TextButton(
          onPressed: _taking ? null : () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton.icon(
          onPressed: controller == null || _error || _taking ? null : _take,
          icon: const Icon(Icons.photo_camera),
          label: Text('profile.camera_take'.tr()),
        ),
      ],
    );
  }
}
