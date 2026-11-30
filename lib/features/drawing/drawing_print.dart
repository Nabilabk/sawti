import 'dart:convert';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/models/drawing.dart';

/// Imprime un dessin seul, centré sur une page A4 (fenêtre d'impression
/// du téléphone ou du navigateur). Importé en `deferred` : `pdf` et
/// `printing` ne sont chargés qu'à la première impression.
Future<void> printDrawing(Drawing drawing, {required String title}) async {
  final comma = drawing.image.indexOf(',');
  if (comma < 0) return;
  final bytes = base64Decode(drawing.image.substring(comma + 1));
  final document = pw.Document(title: title)
    ..addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (context) => pw.Center(
          child: pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain),
        ),
      ),
    );
  await Printing.layoutPdf(name: title, onLayout: (_) async => document.save());
}
