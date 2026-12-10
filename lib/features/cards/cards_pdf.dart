import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show FontWeight;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/pdf_kit.dart';
import '../communication/sentence_bar.dart' show sentenceRoleColor;
import 'card_sheet.dart';

/// Le PDF des cartes, et le nombre d'images introuvables (images en ligne
/// jamais vues, sans Internet).
class CardsPdf {
  const CardsPdf(this.bytes, {this.missingImages = 0});

  final Uint8List bytes;
  final int missingImages;
}

const double _cm = PdfPageFormat.cm;
const _cutColor = PdfColors.grey600;
const _frameColor = PdfColor.fromInt(0xFF7FA7C9);

/// Dessine la feuille [sheet] sur des pages A4, à la taille réelle.
Future<CardsPdf> buildCardsPdf(CardSheet sheet) async {
  final art = await _prepare(sheet);
  final document = pw.Document(title: 'cards.title'.tr(), author: 'Sawti');
  final footer = await pdfLabel(
    'cards.pdf_footer'.tr(),
    maxWidth: (CardSheet.pageWidth - 2 * CardSheet.margin) * _cm,
    size: 10,
    weight: FontWeight.w400,
    color: PdfColors.grey700,
  );

  final pages = switch (sheet.template) {
    CardTemplate.cards => [
      for (final page in chunked(art.cards, sheet.perPage)) _grid(sheet, page),
    ],
    CardTemplate.routine => _strips(sheet, art),
    CardTemplate.firstThen => [_firstThen(sheet, art)],
    CardTemplate.choice => [_choice(sheet, art)],
  };
  for (final page in pages) {
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(CardSheet.margin * _cm),
        build: (context) => pw.Column(
          children: [
            pw.Expanded(
              child: pw.Align(alignment: pw.Alignment.topCenter, child: page),
            ),
            if (footer != null)
              pw.SizedBox(
                height: CardSheet.footer * _cm,
                child: pw.Align(
                  alignment: pw.Alignment.bottomCenter,
                  child: footer.build(),
                ),
              ),
          ],
        ),
      ),
    );
  }
  return CardsPdf(await document.save(), missingImages: art.missing);
}

// -------------------------------------------------------------- préparation

/// Une carte prête : image décodée et mots dessinés.
class _CardArt {
  const _CardArt(this.card, this.side, this.picture, this.words);

  final PrintableCard card;

  /// Côté de la carte, en points.
  final double side;
  final pw.ImageProvider? picture;
  final List<PdfLabel> words;
}

class _SheetArt {
  const _SheetArt(this.cards, this.missing, {this.titles = const []});

  final List<_CardArt> cards;
  final int missing;

  /// Titres du modèle : nom de la routine, « D'abord » et « Ensuite », ou
  /// « Je choisis ».
  final List<PdfLabel?> titles;
}

/// Les titres des tableaux, dans les deux langues : la feuille suit la
/// langue des mots choisie par le parent, pas celle de l'app.
const _first = ("D'abord", 'أولا');
const _then = ('Ensuite', 'ثم');
const _iChoose = ('Je choisis', 'أنا أختار');

Future<_SheetArt> _prepare(CardSheet sheet) async {
  final side = sheet.size.cm * _cm;
  // Plusieurs récompenses se partagent la place d'une carte.
  final rewards = sheet.cards.length - 1;
  final small = sheet.template == CardTemplate.firstThen && rewards > 1;

  final pictures = <String, pw.ImageProvider?>{};
  final cards = <_CardArt>[];
  for (final (index, card) in sheet.cards.indexed) {
    final cardSide = small && index > 0 ? side / 2 : side;
    if (!pictures.containsKey(card.image)) {
      pictures[card.image] = await pdfPicture(
        card.image,
        // Environ 160 pixels par pouce.
        pixels: sheet.size.cm * 65,
      );
    }
    final words = <PdfLabel>[];
    for (final word in card.words(sheet.words)) {
      final label = await pdfLabel(
        word,
        maxWidth: cardSide * 0.8,
        size: cardSide / 9,
      );
      if (label != null) words.add(label);
    }
    cards.add(_CardArt(card, cardSide, pictures[card.image], words));
  }

  String text((String, String) title) {
    final (french, arabic) = title;
    return switch (sheet.words) {
      CardWords.french => french,
      CardWords.arabic => arabic,
      CardWords.both => '$french  ·  $arabic',
      // Sans mot sur les cartes, le tableau garde son titre, dans la
      // langue de l'enfant.
      CardWords.none => sheet.rtl ? arabic : french,
    };
  }

  Future<PdfLabel?> title(String value, double width) => pdfLabel(
    value,
    maxWidth: width,
    size: math.min(22, side / 8),
    weight: FontWeight.w700,
  );

  return _SheetArt(
    cards,
    pictures.values.where((picture) => picture == null).length,
    titles: switch (sheet.template) {
      CardTemplate.cards => const [],
      CardTemplate.routine => [
        await title(sheet.title, side + (CardSheet.tickColumn - 0.4) * _cm),
      ],
      CardTemplate.firstThen => [
        await title(text(_first), side),
        await title(text(_then), side),
      ],
      CardTemplate.choice => [await title(text(_iChoose), side * 2)],
    },
  );
}

// ------------------------------------------------------------------- dessin

PdfColor _roleColor(CardSheet sheet, PrintableCard card) => sheet.roleBorders
    ? PdfColor.fromInt(sentenceRoleColor(card.role).toARGB32())
    : PdfColors.grey400;

/// Une carte : bord de couleur, image, mots.
pw.Widget _card(CardSheet sheet, _CardArt art) {
  final picture = art.picture;
  return pw.SizedBox.square(
    dimension: art.side,
    child: pw.Padding(
      padding: const pw.EdgeInsets.all(0.25 * _cm),
      child: pw.Container(
        padding: pw.EdgeInsets.all(art.side * 0.035),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          border: pw.Border.all(
            color: _roleColor(sheet, art.card),
            width: sheet.roleBorders ? 3.5 : 1,
          ),
          borderRadius: pw.BorderRadius.circular(art.side * 0.07),
        ),
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Expanded(
              child: picture == null
                  ? pw.SizedBox()
                  : pw.Center(child: pw.Image(picture)),
            ),
            for (final word in art.words) word.build(),
          ],
        ),
      ),
    ),
  );
}

/// Des cartes collées les unes aux autres : une seule ligne de découpe
/// entre deux cartes.
pw.Widget _grid(CardSheet sheet, List<_CardArt> page) {
  final side = sheet.size.cm * _cm;
  final lines = chunked(page, sheet.columns);
  final columns = math.min(page.length, sheet.columns);
  return pw.CustomPaint(
    size: PdfPoint(columns * side, lines.length * side),
    foregroundPainter: (canvas, size) {
      _cutStyle(canvas);
      for (var x = 0; x <= columns; x++) {
        canvas.drawLine(x * side, 0, x * side, size.y);
      }
      for (var y = 0; y <= lines.length; y++) {
        canvas.drawLine(0, y * side, size.x, y * side);
      }
      canvas.strokePath();
    },
    child: pw.SizedBox(
      width: columns * side,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          for (final line in lines)
            pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [for (final art in line) _card(sheet, art)],
            ),
        ],
      ),
    ),
  );
}

void _cutStyle(PdfGraphics canvas) {
  canvas
    ..setStrokeColor(_cutColor)
    ..setLineWidth(0.8)
    ..setLineDashPattern(const [5, 4]);
}

/// Un tour en pointillés autour d'une bande ou d'un tableau à découper.
pw.Widget _cutOut(pw.Widget child) => pw.Container(
  decoration: pw.BoxDecoration(
    border: pw.Border.all(
      color: _cutColor,
      width: 0.8,
      style: const pw.BorderStyle(pattern: [5, 4]),
    ),
  ),
  child: child,
);

/// La routine : des bandes verticales, les étapes dans l'ordre, avec une
/// case à cocher.
List<pw.Widget> _strips(CardSheet sheet, _SheetArt art) {
  const tick = CardSheet.tickColumn * _cm;
  final title = art.titles.firstOrNull;
  final strips = [
    for (final steps in chunked(art.cards, sheet.stepsPerStrip))
      _cutOut(
        pw.Column(
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.SizedBox(
              height: CardSheet.stripTitle * _cm,
              child: pw.Center(child: title?.build() ?? pw.SizedBox()),
            ),
            for (final step in steps)
              pw.Row(
                mainAxisSize: pw.MainAxisSize.min,
                children: [
                  _card(sheet, step),
                  pw.SizedBox(
                    width: tick,
                    child: pw.Center(
                      child: pw.Container(
                        width: 0.8 * _cm,
                        height: 0.8 * _cm,
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: _frameColor, width: 2),
                          borderRadius: pw.BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
  ];
  return [
    for (final page in chunked(strips, sheet.stripsPerPage))
      pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: page,
      ),
  ];
}

/// « D'abord » la tâche → « Ensuite » la ou les récompenses.
pw.Widget _firstThen(CardSheet sheet, _SheetArt art) {
  final side = sheet.size.cm * _cm;
  pw.Widget column(PdfLabel? title, pw.Widget content) => pw.Column(
    mainAxisSize: pw.MainAxisSize.min,
    children: [
      pw.SizedBox(
        height: 1.2 * _cm,
        child: pw.Center(child: title?.build() ?? pw.SizedBox()),
      ),
      pw.SizedBox.square(
        dimension: side,
        child: pw.Center(child: content),
      ),
    ],
  );
  final rewards = art.cards.skip(1).toList();
  final parts = [
    column(art.titles.first, _card(sheet, art.cards.first)),
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 1.2 * _cm),
      child: pw.SizedBox(
        width: 1.2 * _cm,
        height: side,
        child: pw.Center(
          child: pw.CustomPaint(
            size: const PdfPoint(0.9 * _cm, 0.9 * _cm),
            painter: (canvas, size) => _arrow(canvas, size, rtl: sheet.rtl),
          ),
        ),
      ),
    ),
    column(
      art.titles.last,
      pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          for (final line in chunked(rewards, 2))
            pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [for (final reward in line) _card(sheet, reward)],
            ),
        ],
      ),
    ),
  ];
  return _cutOut(
    pw.Padding(
      padding: const pw.EdgeInsets.all(0.2 * _cm),
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: sheet.rtl ? parts.reversed.toList() : parts,
      ),
    ),
  );
}

void _arrow(PdfGraphics canvas, PdfPoint size, {required bool rtl}) {
  final tip = rtl ? 0.0 : size.x;
  final base = rtl ? size.x : 0.0;
  canvas
    ..setFillColor(_frameColor)
    ..moveTo(base, 0)
    ..lineTo(base, size.y)
    ..lineTo(tip, size.y / 2)
    ..closePath()
    ..fillPath();
}

/// « Je choisis » : 2 à 4 images, deux par ligne.
pw.Widget _choice(CardSheet sheet, _SheetArt art) {
  return _cutOut(
    pw.Padding(
      padding: const pw.EdgeInsets.all(0.2 * _cm),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.SizedBox(
            height: 1.4 * _cm,
            child: pw.Center(
              child: art.titles.firstOrNull?.build() ?? pw.SizedBox(),
            ),
          ),
          for (final line in chunked(art.cards, 2))
            pw.Row(
              mainAxisSize: pw.MainAxisSize.min,
              children: [for (final option in line) _card(sheet, option)],
            ),
        ],
      ),
    ),
  );
}
