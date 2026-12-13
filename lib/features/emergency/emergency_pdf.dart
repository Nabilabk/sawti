import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/pdf_logo.dart';
import '../../data/models/child.dart';
import '../../data/models/emergency_card.dart';
import 'emergency_labels.dart';

/// Taille d'une carte de crédit (ISO 7810 ID-1) : 85,6 × 54 mm.
const double _cardWidth = 85.6 * PdfPageFormat.mm;
const double _cardHeight = 53.98 * PdfPageFormat.mm;

const PdfColor _red = PdfColor.fromInt(0xFFC62828);
const PdfColor _ink = PdfColor.fromInt(0xFF1F2933);
const PdfColor _muted = PdfColor.fromInt(0xFF5B6875);
const PdfColor _green = PdfColor.fromInt(0xFF1B7F4C);

/// Polices du PDF, embarquées dans l'app (marche sans Internet) : Baloo
/// Bhaijaan 2 (latin et arabe), avec les formes de présentation arabes
/// dont le paquet `pdf` a besoin (tool/fonts/make_pdf_arabic_font.py).
Future<pw.ThemeData> _theme() async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/SawtiPdfArabic-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/SawtiPdfArabic-Bold.ttf'),
  );
  return pw.ThemeData.withFont(base: regular, bold: bold);
}

/// La photo de l'enfant (`data:image/jpeg;base64,...`), ou `null`.
pw.ImageProvider? _photo(String photo) {
  if (!photo.startsWith('data:image/')) return null;
  final comma = photo.indexOf(',');
  if (comma < 0) return null;
  try {
    return pw.MemoryImage(base64Decode(photo.substring(comma + 1)));
  } catch (_) {
    return null;
  }
}

/// Fiche d'urgence au format carte de crédit, sur une page A4 : le recto
/// et le verso côte à côte, entourés de pointillés. On découpe le
/// rectangle, on plie au milieu, et la carte va dans le cartable.
Future<Uint8List> buildEmergencyPdf({
  required Child child,
  required EmergencyCard card,
  required BilingualLabels labels,
}) async {
  final document = pw.Document(
    title: '${labels.fr('title')} – ${child.firstName}',
    author: 'Sawti',
  );
  final photo = _photo(child.photo);
  final logo = await loadPdfLogo();

  pw.Widget bilingual(String key, {double size = 6, PdfColor color = _muted}) {
    final style = pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: pw.FontWeight.bold,
    );
    return pw.Row(
      children: [
        pw.Expanded(child: pw.Text(labels.fr(key), style: style)),
        pw.Text(
          labels.ar(key),
          style: style,
          textDirection: pw.TextDirection.rtl,
        ),
      ],
    );
  }

  /// Une phrase cochée : français à gauche, arabe à droite.
  pw.Widget line(String key, {double size = 5.6}) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 1),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          '• ',
          style: pw.TextStyle(fontSize: size, color: _red),
        ),
        pw.Expanded(
          child: pw.Text(
            labels.fr(key),
            maxLines: 1,
            style: pw.TextStyle(fontSize: size, color: _ink),
          ),
        ),
        pw.SizedBox(width: 3),
        pw.Expanded(
          child: pw.Text(
            labels.ar(key),
            maxLines: 1,
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(fontSize: size, color: _ink),
          ),
        ),
      ],
    ),
  );

  /// Un texte libre du parent, avec son titre bilingue.
  pw.Widget free(String key, String text, {PdfColor color = _muted}) {
    if (text.trim().isEmpty) return pw.SizedBox();
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          bilingual(key, size: 5.2, color: color),
          pw.Text(
            text.trim(),
            maxLines: 1,
            overflow: pw.TextOverflow.clip,
            style: const pw.TextStyle(fontSize: 6, color: _ink),
          ),
        ],
      ),
    );
  }

  pw.Widget face(pw.Widget content) => pw.Container(
    width: _cardWidth,
    height: _cardHeight,
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: PdfColors.grey500, width: 0.6),
    ),
    child: content,
  );

  final contacts = card.filledContacts;
  final age = child.age;

  // Recto : qui je suis, et qui appeler.
  final front = face(
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          color: _red,
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Text(
                  labels.fr('heading'),
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Text(
                labels.ar('heading'),
                textDirection: pw.TextDirection.rtl,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        pw.Expanded(
          child: pw.Padding(
            padding: const pw.EdgeInsets.all(5),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 15 * PdfPageFormat.mm,
                      height: 15 * PdfPageFormat.mm,
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey200,
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      alignment: pw.Alignment.center,
                      child: photo == null
                          ? pw.Text(
                              child.firstName.isEmpty
                                  ? '?'
                                  : child.firstName
                                        .substring(0, 1)
                                        .toUpperCase(),
                              style: pw.TextStyle(
                                fontSize: 18,
                                fontWeight: pw.FontWeight.bold,
                                color: _muted,
                              ),
                            )
                          : pw.ClipRRect(
                              horizontalRadius: 4,
                              verticalRadius: 4,
                              child: pw.Image(photo, fit: pw.BoxFit.cover),
                            ),
                    ),
                    pw.SizedBox(width: 5),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            child.firstName,
                            maxLines: 1,
                            style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              color: _ink,
                            ),
                          ),
                          if (age > 0)
                            pw.Row(
                              children: [
                                pw.Expanded(
                                  child: pw.Text(
                                    labels.fr('age').replaceAll('{}', '$age'),
                                    style: const pw.TextStyle(
                                      fontSize: 6,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                                pw.Text(
                                  labels.ar('age').replaceAll('{}', '$age'),
                                  textDirection: pw.TextDirection.rtl,
                                  style: const pw.TextStyle(
                                    fontSize: 6,
                                    color: _ink,
                                  ),
                                ),
                              ],
                            ),
                          bilingual('autism_note', size: 6.2, color: _ink),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                if (contacts.isNotEmpty)
                  bilingual('contacts', size: 6, color: _green),
                for (final contact in contacts.take(3))
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          [
                            contact.name,
                            if (contact.relation.trim().isNotEmpty)
                              '(${contact.relation})',
                          ].join(' '),
                          maxLines: 1,
                          style: const pw.TextStyle(fontSize: 6.5, color: _ink),
                        ),
                      ),
                      pw.Text(
                        contact.phone,
                        style: pw.TextStyle(
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _ink,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  // Verso : comment m'aider, santé, communication.
  final back = face(
    pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          if (card.help.isNotEmpty) ...[
            bilingual('how_to_help', size: 6, color: _red),
            for (final key in card.help.take(card.hasHealth ? 4 : 6))
              line('help_$key'),
            pw.SizedBox(height: 1.5),
          ],
          if (card.hasHealth) ...[
            free('allergies', card.allergies, color: _red),
            free('medications', card.medications, color: _red),
            free('medical', card.medical, color: _red),
          ],
          if (card.speech.isNotEmpty) line('speech_${card.speech}'),
          if (card.tools.isNotEmpty) line('tool_${card.tools.first}'),
        ],
      ),
    ),
  );

  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      theme: await _theme(),
      margin: const pw.EdgeInsets.all(36),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              pw.Expanded(
                child: pw.Text(
                  '${labels.fr('title')} – ${child.firstName}',
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              if (logo != null)
                pw.SizedBox(width: 36, height: 36, child: pw.Image(logo)),
            ],
          ),
          pw.Text(
            labels.ar('title'),
            textDirection: pw.TextDirection.rtl,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            labels.fr('print_hint'),
            style: const pw.TextStyle(fontSize: 10, color: _muted),
          ),
          pw.Text(
            labels.ar('print_hint'),
            textDirection: pw.TextDirection.rtl,
            style: const pw.TextStyle(fontSize: 10, color: _muted),
          ),
          pw.SizedBox(height: 24),
          // Recto et verso côte à côte : découper le contour en
          // pointillés, plier sur le trait du milieu.
          pw.Container(
            padding: const pw.EdgeInsets.all(4),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(
                color: PdfColors.grey600,
                width: 0.8,
                style: pw.BorderStyle.dashed,
              ),
            ),
            child: pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [front, back],
            ),
          ),
        ],
      ),
    ),
  );
  return document.save();
}

/// Aperçu, impression ou partage du PDF (fenêtre du téléphone).
Future<void> printEmergencyCard({
  required Child child,
  required EmergencyCard card,
  required BilingualLabels labels,
}) async {
  final bytes = await buildEmergencyPdf(
    child: child,
    card: card,
    labels: labels,
  );
  final safeName = child.firstName.replaceAll(RegExp(r'[^\w]+'), '_');
  await Printing.layoutPdf(
    name: 'fiche_urgence_$safeName.pdf',
    onLayout: (_) async => bytes,
  );
}
