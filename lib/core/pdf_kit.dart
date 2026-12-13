import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../app/theme.dart';
import 'pictogram_image.dart';

/// Outils communs aux PDF en images (cartes à imprimer, album).
///
/// Les textes y sont dessinés par Flutter puis insérés comme images :
/// l'arabe est bien lié, et rien n'est téléchargé (les polices de l'app
/// suffisent), donc ces PDF marchent sans Internet.

/// Largeur maximale d'une image dans le PDF, en pixels : nette à 8 cm
/// (environ 160 points par pouce) sans alourdir le fichier.
const int _picturePixels = 500;

/// L'image d'un pictogramme, d'une photo ou d'un dessin (`assets/...`,
/// `data:...` ou `https://...`), prête pour le PDF. `null` si elle est
/// introuvable (image en ligne jamais vue, sans Internet).
Future<pw.ImageProvider?> pdfPicture(
  String image, {
  int pixels = _picturePixels,
}) async {
  if (image.isEmpty) return null;
  ui.Codec? codec;
  ui.Image? decoded;
  try {
    codec = await ui.instantiateImageCodec(
      await _imageBytes(image),
      targetWidth: pixels,
      allowUpscaling: false,
    );
    decoded = (await codec.getNextFrame()).image;
    return await _toPdf(decoded);
  } catch (error) {
    debugPrint('Image absente du PDF : $error');
    return null;
  } finally {
    decoded?.dispose();
    codec?.dispose();
  }
}

Future<Uint8List> _imageBytes(String image) async {
  if (image.startsWith('data:')) {
    return base64Decode(image.substring(image.indexOf(',') + 1));
  }
  if (image.startsWith('http')) {
    // Le même cache que `CachedNetworkImage` : une image déjà vue est là.
    final file = await DefaultCacheManager().getSingleFile(image);
    return file.readAsBytes();
  }
  final data = await rootBundle.load(assetImagePath(image));
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

Future<pw.ImageProvider?> _toPdf(ui.Image image) async {
  final data = await image.toByteData(
    format: ui.ImageByteFormat.rawStraightRgba,
  );
  if (data == null) return null;
  return pw.RawImage(
    bytes: data.buffer.asUint8List(),
    width: image.width,
    height: image.height,
  );
}

/// Un texte dessiné, avec sa taille dans le PDF (en points).
class PdfLabel {
  const PdfLabel(this.image, this.width, this.height);

  final pw.ImageProvider image;
  final double width;
  final double height;

  pw.Widget build() => pw.Image(image, width: width, height: height);
}

/// Dessine [text] sur [maxWidth] points au plus. La taille diminue
/// (jusqu'à la moitié de [size]) pour tenir sur [maxLines] lignes.
Future<PdfLabel?> pdfLabel(
  String text, {
  required double maxWidth,
  double size = 14,
  int maxLines = 1,
  FontWeight weight = FontWeight.w600,
  PdfColor color = PdfColors.black,
  TextAlign align = TextAlign.center,
}) async {
  final value = text.trim();
  if (value.isEmpty || maxWidth <= 0) return null;
  final rtl = RegExp(r'[؀-ۿ]').hasMatch(value);

  TextPainter layout(double fontSize) => TextPainter(
    text: TextSpan(
      text: value,
      style: TextStyle(
        // Latin et arabe dans la même police.
        fontFamily: AppTheme.childFont,
        fontSize: fontSize,
        fontWeight: weight,
        height: 1.25,
        color: Color(color.toInt()),
      ),
    ),
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    textAlign: align,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);

  var fontSize = size;
  var painter = layout(fontSize);
  while (painter.didExceedMaxLines && fontSize > size / 2) {
    painter.dispose();
    fontSize -= 1;
    painter = layout(fontSize);
  }

  // 4 pixels par point : environ 290 points par pouce, net une fois imprimé.
  const scale = 4.0;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..scale(scale);
  painter.paint(canvas, Offset.zero);
  final picture = recorder.endRecording();
  ui.Image? image;
  try {
    image = await picture.toImage(
      (painter.width * scale).ceil(),
      (painter.height * scale).ceil(),
    );
    final provider = await _toPdf(image);
    return provider == null
        ? null
        : PdfLabel(provider, painter.width, painter.height);
  } finally {
    image?.dispose();
    picture.dispose();
    painter.dispose();
  }
}
