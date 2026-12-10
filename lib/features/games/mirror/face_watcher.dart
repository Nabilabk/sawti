import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Ce que la caméra voit du visage. `null` quand l'analyse n'est pas
/// possible.
class FaceReading {
  const FaceReading({
    this.smiling,
    this.leftEyeOpen,
    this.rightEyeOpen,
    this.mouthOpen,
    this.mouthCornersDown,
    this.headTilt,
    this.headPitch,
  });

  /// Probabilités entre 0 et 1.
  final double? smiling;
  final double? leftEyeOpen;
  final double? rightEyeOpen;

  /// Écart entre les lèvres, rapporté à la hauteur du visage (0 : bouche
  /// fermée, ~0,1 : grande ouverte).
  final double? mouthOpen;

  /// Coins de la bouche sous le milieu des lèvres, rapporté à la hauteur
  /// du visage : positif quand la bouche fait la moue (triste), négatif
  /// quand elle sourit.
  final double? mouthCornersDown;

  /// Tête penchée sur le côté, en degrés (le signe donne le côté).
  final double? headTilt;

  /// Tête levée (positif) ou baissée (négatif), en degrés.
  final double? headPitch;
}

/// Lit la bouche dans les contours du visage (ML Kit).
({double? open, double? cornersDown}) _mouth(Face face) {
  final upper = face.contours[FaceContourType.upperLipBottom]?.points;
  final lower = face.contours[FaceContourType.lowerLipTop]?.points;
  final height = face.boundingBox.height;
  if (upper == null || lower == null || upper.length < 3 || height <= 0) {
    return (open: null, cornersDown: null);
  }
  final top = upper[upper.length ~/ 2].y;
  final bottom = lower[lower.length ~/ 2].y;
  final corners = (upper.first.y + upper.last.y) / 2;
  return (
    open: ((bottom - top) / height).clamp(0, 1).toDouble(),
    cornersDown: (corners - top) / height,
  );
}

/// Pourquoi la caméra n'est pas utilisée.
enum CameraProblem {
  /// Le parent a coupé la caméra dans les réglages.
  off,

  /// Le téléphone a refusé l'autorisation.
  denied,

  /// Pas de caméra, ou elle n'a pas pu s'ouvrir.
  unavailable,
}

/// La caméra de face, comme un miroir, et l'analyse du visage sur le
/// téléphone (ML Kit). Aucune image n'est enregistrée ni envoyée : chaque
/// image est analysée puis oubliée.
class FaceWatcher {
  FaceWatcher({required this.onReading});

  /// Appelé à chaque visage analysé (une dizaine de fois par seconde au
  /// plus). `null` : aucun visage dans l'image.
  final ValueChanged<FaceReading?> onReading;

  CameraController? _controller;
  FaceDetector? _detector;
  CameraDescription? _camera;
  bool _busy = false;
  bool _closed = false;

  CameraController? get controller => _controller;

  /// La caméra s'affiche (téléphone, tablette, navigateur).
  static bool get previewSupported =>
      kIsWeb || Platform.isAndroid || Platform.isIOS;

  /// L'analyse du visage marche (téléphone et tablette Android ou iOS).
  static bool get detectionSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Ouvre la caméra de face. Renvoie le problème rencontré, ou `null` si
  /// tout va bien.
  Future<CameraProblem?> open() async {
    if (!previewSupported) return CameraProblem.unavailable;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return CameraProblem.unavailable;
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: kIsWeb
            ? null
            : Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (_closed) {
        await controller.dispose();
        return null;
      }
      _camera = camera;
      _controller = controller;
      if (detectionSupported) {
        _detector = FaceDetector(
          options: FaceDetectorOptions(
            enableClassification: true,
            // La bouche (ouverte, coins vers le bas) se lit dans les
            // contours, calculés pour le visage le plus grand.
            enableContours: true,
            minFaceSize: 0.2,
          ),
        );
        await controller.startImageStream(_analyse);
      }
      return null;
    } on CameraException catch (error) {
      debugPrint('Caméra du miroir : ${error.code}');
      return error.code.startsWith('CameraAccess')
          ? CameraProblem.denied
          : CameraProblem.unavailable;
    } catch (error) {
      debugPrint('Caméra du miroir impossible : $error');
      return CameraProblem.unavailable;
    }
  }

  Future<void> _analyse(CameraImage image) async {
    final detector = _detector;
    if (_busy || _closed || detector == null) return;
    final input = _inputImage(image);
    if (input == null) return;
    _busy = true;
    try {
      final faces = await detector.processImage(input);
      if (_closed) return;
      if (faces.isEmpty) {
        onReading(null);
      } else {
        // Le plus grand visage : celui de l'enfant, devant l'écran.
        final face = faces.reduce(
          (a, b) =>
              a.boundingBox.width * a.boundingBox.height >=
                  b.boundingBox.width * b.boundingBox.height
              ? a
              : b,
        );
        final mouth = _mouth(face);
        onReading(
          FaceReading(
            smiling: face.smilingProbability,
            leftEyeOpen: face.leftEyeOpenProbability,
            rightEyeOpen: face.rightEyeOpenProbability,
            mouthOpen: mouth.open,
            mouthCornersDown: mouth.cornersDown,
            headTilt: face.headEulerAngleZ,
            headPitch: face.headEulerAngleX,
          ),
        );
      }
    } catch (error) {
      debugPrint('Analyse du visage impossible : $error');
    } finally {
      _busy = false;
    }
  }

  static const Map<DeviceOrientation, int> _degrees = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// L'image de la caméra au format attendu par ML Kit (NV21 sur Android,
  /// BGRA sur iOS), tournée comme l'écran.
  InputImage? _inputImage(CameraImage image) {
    final camera = _camera;
    final controller = _controller;
    if (camera == null || controller == null) return null;
    final sensor = camera.sensorOrientation;
    InputImageRotation? rotation;
    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensor);
    } else {
      final device = _degrees[controller.value.deviceOrientation];
      if (device == null) return null;
      final degrees = camera.lensDirection == CameraLensDirection.front
          ? (sensor + device) % 360
          : (sensor - device + 360) % 360;
      rotation = InputImageRotationValue.fromRawValue(degrees);
    }
    if (rotation == null) return null;
    final format = InputImageFormatValue.fromRawValue(image.format.raw as int);
    if (format == null ||
        (Platform.isAndroid && format != InputImageFormat.nv21) ||
        (Platform.isIOS && format != InputImageFormat.bgra8888) ||
        image.planes.length != 1) {
      return null;
    }
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  Future<void> close() async {
    _closed = true;
    final controller = _controller;
    _controller = null;
    try {
      if (controller != null && controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {
      // La caméra est peut-être déjà fermée par le téléphone.
    }
    await controller?.dispose();
    await _detector?.close();
    _detector = null;
  }
}
