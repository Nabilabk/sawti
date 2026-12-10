import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/painting.dart' show FontWeight, TextAlign;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/pdf_kit.dart';
import '../../core/widgets/pdf_preview_page.dart';
import '../../data/child_profile.dart';
import '../../data/models/child.dart';
import 'album_entries.dart';
import 'album_widgets.dart';

/// Au-delà, le PDF serait trop lourd pour un petit téléphone : les
/// souvenirs les plus récents sont gardés.
const int _maxDrawings = 40;
const int _maxLines = 150;

const double _cm = PdfPageFormat.cm;
const double _margin = 1.5 * _cm;
final double _width = PdfPageFormat.a4.width - 2 * _margin;
const _ink = PdfColor.fromInt(0xFF3E6F96);
const _blue = PdfColor.fromInt(0xFF7FA7C9);
const _gold = PdfColor.fromInt(0xFFE9B949);

/// L'album souvenir : une couverture (avatar et prénom), les badges, puis
/// les journées [days], de la plus ancienne à la plus récente.
Future<PdfFile> buildAlbumPdf({
  required Child child,
  required List<AlbumDay> days,
  required String language,
  Map<String, String> arabicSentences = const {},
}) async {
  final rtl = language == 'ar';
  final direction = rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final dates = DateFormat.yMMMMd(language);
  final document = pw.Document(
    title: 'album.title_of'.tr(args: [child.firstName]),
    author: 'Sawti',
  );

  // ------------------------------------------------------------ couverture
  final drawnAvatar = isAvatar(child.avatar);
  final avatar = await pdfPicture(
    drawnAvatar ? avatarAsset(child.avatar) : child.photo,
  );
  final title = await pdfLabel(
    'album.title_of'.tr(args: [child.firstName]),
    maxWidth: _width * 0.8,
    size: 34,
    maxLines: 2,
    weight: FontWeight.w700,
    color: _ink,
  );
  final period = await pdfLabel(
    'album.pdf_period'.tr(
      args: [dates.format(days.last.day), dates.format(days.first.day)],
    ),
    maxWidth: _width * 0.8,
    size: 16,
    maxLines: 2,
    color: PdfColors.grey700,
  );
  final signature = await pdfLabel(
    'Sawti',
    maxWidth: _width,
    size: 14,
    color: _blue,
  );
  document.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(_margin),
      build: (context) => pw.Container(
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _blue, width: 4),
          borderRadius: pw.BorderRadius.circular(24),
        ),
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Spacer(),
            if (avatar != null)
              pw.Container(
                width: 8 * _cm,
                height: 8 * _cm,
                padding: pw.EdgeInsets.all(drawnAvatar ? 1.3 * _cm : 6),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  shape: pw.BoxShape.circle,
                  border: pw.Border.all(color: _gold, width: 6),
                ),
                // Une photo remplit tout le rond.
                child: drawnAvatar
                    ? pw.Image(avatar)
                    : pw.ClipOval(
                        child: pw.Image(avatar, fit: pw.BoxFit.cover),
                      ),
              ),
            pw.SizedBox(height: 1.2 * _cm),
            pw.SizedBox(
              width: _width,
              child: pw.Center(child: title?.build()),
            ),
            pw.SizedBox(height: 0.5 * _cm),
            ?period?.build(),
            pw.Spacer(),
            ?signature?.build(),
            pw.SizedBox(height: 0.8 * _cm),
          ],
        ),
      ),
    ),
  );

  // ---------------------------------------------------------------- badges
  final content = <pw.Widget>[];
  Future<void> heading(String text) async {
    final label = await pdfLabel(
      text,
      maxWidth: _width,
      size: 20,
      weight: FontWeight.w700,
      color: _ink,
      align: TextAlign.start,
    );
    if (label != null) content.add(label.build());
    content.add(pw.SizedBox(height: 0.4 * _cm));
  }

  final badges = [for (final day in days) ...day.of(AlbumKind.badge)];
  if (badges.isNotEmpty) {
    await heading('album.pdf_badges'.tr(args: ['${badges.length}']));
    final tiles = <pw.Widget>[];
    for (final entry in badges) {
      final badge = entry.badge;
      if (badge == null) continue;
      final picture = await pdfPicture(badge.image, pixels: 240);
      final name = await pdfLabel(
        badge.name(language),
        maxWidth: 3.8 * _cm,
        size: 11,
        maxLines: 2,
      );
      tiles.add(
        pw.SizedBox(
          width: 4 * _cm,
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Container(
                width: 2.8 * _cm,
                height: 2.8 * _cm,
                padding: const pw.EdgeInsets.all(0.45 * _cm),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  shape: pw.BoxShape.circle,
                  border: pw.Border.all(color: _gold, width: 4),
                ),
                child: picture == null ? null : pw.Image(picture),
              ),
              pw.SizedBox(height: 4),
              ?name?.build(),
            ],
          ),
        ),
      );
    }
    content
      ..add(pw.Wrap(spacing: 0.4 * _cm, runSpacing: 0.5 * _cm, children: tiles))
      ..add(pw.SizedBox(height: 0.9 * _cm));
  }

  // -------------------------------------------------------------- journées
  var drawings = 0;
  var lines = 0;
  var shortened = false;
  final blocks = <List<pw.Widget>>[];
  // Du plus récent au plus ancien, pour garder les plus récents.
  for (final day in days) {
    final block = <pw.Widget>[];
    final pictures = <pw.Widget>[];
    for (final entry in day.of(AlbumKind.drawing)) {
      final drawing = entry.drawing;
      if (drawing == null) continue;
      if (drawings >= _maxDrawings) {
        shortened = true;
        break;
      }
      final picture = await pdfPicture(drawing.image, pixels: 420);
      if (picture == null) continue;
      drawings++;
      final text = await pdfLabel(
        drawing.text(language),
        maxWidth: 7.8 * _cm,
        size: 11,
        maxLines: 2,
      );
      pictures.add(
        pw.Container(
          width: 8.6 * _cm,
          padding: const pw.EdgeInsets.all(0.3 * _cm),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey300),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.SizedBox(
                height: 5.8 * _cm,
                child: pw.Center(child: pw.Image(picture)),
              ),
              if (text != null) ...[pw.SizedBox(height: 4), text.build()],
            ],
          ),
        ),
      );
    }
    final rows = <pw.Widget>[];
    for (final entry in day.entries) {
      if (entry.kind == AlbumKind.badge || entry.kind == AlbumKind.drawing) {
        continue;
      }
      if (lines >= _maxLines) {
        shortened = true;
        break;
      }
      final text = await pdfLabel(
        albumText(entry, language, arabicSentences: arabicSentences),
        maxWidth: _width - 1 * _cm,
        size: 12,
        maxLines: 2,
        weight: FontWeight.w400,
        align: TextAlign.start,
      );
      if (text == null) continue;
      lines++;
      rows.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 5),
          child: pw.Row(
            children: [
              pw.Container(
                width: 9,
                height: 9,
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromInt(
                    albumStyle(entry.kind).color.toARGB32(),
                  ),
                  shape: pw.BoxShape.circle,
                ),
              ),
              pw.SizedBox(width: 9),
              text.build(),
            ],
          ),
        ),
      );
    }
    // Un jour avec seulement un badge : il est déjà plus haut.
    if (pictures.isEmpty && rows.isEmpty) continue;
    final date = await pdfLabel(
      DateFormat.yMMMMEEEEd(language).format(day.day),
      maxWidth: _width,
      size: 14,
      weight: FontWeight.w700,
      color: _ink,
      align: TextAlign.start,
    );
    if (date != null) block.add(date.build());
    block.add(pw.Divider(color: _blue, height: 10, thickness: 1));
    for (var i = 0; i < pictures.length; i += 2) {
      block
        ..add(
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final picture in pictures.sublist(
                i,
                math.min(i + 2, pictures.length),
              ))
                pw.Padding(
                  padding: const pw.EdgeInsets.only(right: 0.3 * _cm),
                  child: picture,
                ),
            ],
          ),
        )
        ..add(pw.SizedBox(height: 0.3 * _cm));
    }
    block
      ..addAll(rows)
      ..add(pw.SizedBox(height: 0.5 * _cm));
    // La date reste avec ce qui la suit, jamais seule en bas de page.
    const kept = 3;
    blocks.add([
      pw.Inseparable(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: block.take(kept).toList(),
        ),
      ),
      ...block.skip(kept),
    ]);
  }
  if (blocks.isNotEmpty) {
    await heading('album.memories'.tr());
    // Comme un livre : on commence par le plus ancien.
    for (final block in blocks.reversed) {
      content.addAll(block);
    }
  }

  if (content.isNotEmpty) {
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(_margin),
        textDirection: direction,
        // « start » suit le sens de lecture : à droite en arabe.
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        maxPages: 100,
        build: (context) => content,
      ),
    );
  }
  return PdfFile(
    await document.save(),
    warnings: [if (shortened) 'album.pdf_shortened'.tr()],
  );
}
