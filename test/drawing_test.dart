import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/drawing.dart';
import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/features/drawing/coloring_pages.dart';
import 'package:autism_app/features/drawing/drawing_elements.dart';
import 'package:autism_app/features/drawing/drawing_prefs.dart';
import 'package:autism_app/features/drawing/finish_screen.dart';
import 'package:autism_app/features/drawing/guided_drawings.dart';

/// Une image blanche de 5 × 5 coupée en deux par une colonne noire (x = 2).
Uint8List _split() {
  final pixels = Uint8List(5 * 5 * 4);
  for (var y = 0; y < 5; y++) {
    for (var x = 0; x < 5; x++) {
      final i = (y * 5 + x) * 4;
      final v = x == 2 ? 0 : 255;
      pixels
        ..[i] = v
        ..[i + 1] = v
        ..[i + 2] = v
        ..[i + 3] = 255;
    }
  }
  return pixels;
}

int _red(Uint8List p, int x, int y) => p[(y * 5 + x) * 4];
int _green(Uint8List p, int x, int y) => p[(y * 5 + x) * 4 + 1];

void main() {
  test('le remplissage s\'arrête au contour', () {
    final pixels = _split();
    const color = Color(0xFF64B5F6);
    expect(floodFill(pixels, 5, 5, 0, 0, color), isTrue);
    expect(_red(pixels, 1, 4), 0x64);
    expect(_green(pixels, 1, 4), 0xB5);
    // Le contour et l'autre moitié ne changent pas.
    expect(_red(pixels, 2, 2), 0);
    expect(_red(pixels, 4, 4), 255);
  });

  test('un appui sur le contour ou la même couleur ne change rien', () {
    final pixels = _split();
    expect(floodFill(pixels, 5, 5, 2, 1, Colors.red), isFalse);
    expect(floodFill(pixels, 5, 5, 0, 0, Colors.white), isFalse);
    expect(floodFill(pixels, 5, 5, 9, 9, Colors.red), isFalse);
  });

  test('10 pages à colorier, ids uniques', () {
    expect(coloringPages, hasLength(10));
    expect({for (final p in coloringPages) p.id}, hasLength(10));
    expect(coloringPageById('maison'), isNotNull);
    expect(coloringPageById('inconnue'), isNull);
  });

  test('dessin : toMap / fromMap', () {
    final drawing = Drawing(
      id: 'd1',
      image: 'data:image/png;base64,AAAA',
      kind: Drawing.kindColoring,
      page: 'chat',
      createdAt: DateTime(2026, 12, 6, 15),
    );
    final back = Drawing.fromMap('d1', drawing.toMap());
    expect(back.image, drawing.image);
    expect(back.isColoring, isTrue);
    expect(back.page, 'chat');
    expect(back.createdAt, drawing.createdAt);
  });

  test('dessin : cadre, mots, étoile, réaction et détails', () {
    final drawing = Drawing(
      id: 'd2',
      image: 'data:image/png;base64,AAAA',
      kind: Drawing.kindGuided,
      page: 'soleil',
      createdAt: DateTime(2026, 12, 1),
      frame: 'or',
      pictogramIds: const ['maison'],
      textFr: 'Mon dessin : maison.',
      favorite: true,
      shown: true,
      reaction: Drawing.reactionHeart,
      durationSeconds: 420,
      colorCount: 5,
      stampCount: 1,
    );
    final back = Drawing.fromMap('d2', drawing.toMap());
    expect(back.isGuided, isTrue);
    expect(back.frame, 'or');
    expect(back.pictogramIds, ['maison']);
    expect(back.text('fr'), 'Mon dessin : maison.');
    expect(back.favorite && back.shown && back.hasReaction, isTrue);
    expect(back.durationSeconds, 420);
    expect(back.colorCount, 5);
    expect(back.stampCount, 1);
    // Les champs vides ne sont pas écrits.
    final plain = Drawing(
      id: 'd3',
      image: 'x',
      kind: Drawing.kindFree,
      createdAt: DateTime(2026),
    ).toMap();
    expect(plain.keys, unorderedEquals(['image', 'type', 'creeLe']));
  });

  test('brouillon : traits, tampons et formes gardés tels quels', () {
    final stroke = Stroke(
      color: const Color(0xFF64B5F6),
      width: 0.03,
      mirror: true,
    )..points.addAll(const [Offset(0.1, 0.2), Offset(0.3, 0.4)]);
    final draft = DrawingDraft(
      elements: [
        stroke,
        Stamp(
          image: 'assets/pictograms/maison.webp',
          center: const Offset(0.5, 0.5),
          size: 0.3,
        ),
        ShapeMark(
          shape: 'etoile',
          center: const Offset(0.2, 0.8),
          color: const Color(0xFFE57373),
        ),
      ],
      paper: Paper.dots,
      seconds: 90,
    );
    final back = DrawingDraft.decode(draft.encode())!;
    expect(back.paper, Paper.dots);
    expect(back.seconds, 90);
    expect(back.elements, hasLength(3));
    final s = back.elements[0] as Stroke;
    expect(s.mirror, isTrue);
    expect(s.points, const [Offset(0.1, 0.2), Offset(0.3, 0.4)]);
    expect((back.elements[1] as Stamp).size, 0.3);
    expect((back.elements[2] as ShapeMark).shape, 'etoile');
    expect(DrawingDraft.decode('pas du json'), isNull);
  });

  test('« C\'est quoi, ton dessin ? » : la phrase lue', () {
    const maison = Pictogram(
      id: 'maison',
      labelFr: 'maison',
      labelAr: 'منزل',
      image: '',
      category: 'lieux',
      articleFr: 'une',
    );
    const soleil = Pictogram(
      id: 'soleil',
      labelFr: 'soleil',
      labelAr: 'شمس',
      image: '',
      category: 'objets',
      articleFr: 'un',
    );
    expect(
      drawingSentence([maison, soleil], 'fr'),
      'Mon dessin : une maison et un soleil.',
    );
    expect(drawingSentence([maison, soleil], 'ar'), 'رسمي: منزل وشمس.');
    expect(drawingSentence([], 'fr'), isEmpty);
  });

  test('dessine avec moi : un tracé proche des points finit l\'étape', () {
    final sun = guidedDrawingById('soleil')!;
    final circle = sun.steps.first;
    final traced = [
      for (final p in circle.paths.first) p + const Offset(0.02, 0),
    ];
    expect(stepCoverage(circle, traced), greaterThan(0.9));
    expect(stepCoverage(circle, const [Offset(0.05, 0.05)]), lessThan(0.1));
  });

  testWidgets('coloriage : chaque numéro est dans une zone, pas sur un trait', (
    tester,
  ) async {
    await tester.runAsync(() async {
      for (final page in coloringPages) {
        final image = await renderColoringPage(page);
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final pixels = data!.buffer.asUint8List();
        for (final zone in page.zones) {
          final i = (zone.y.round() * coloringSize + zone.x.round()) * 4;
          expect(
            pixels[i] + pixels[i + 1] + pixels[i + 2],
            greaterThan(600),
            reason: '${page.id} (${zone.x}, ${zone.y})',
          );
        }
      }
    });
  });

  test('crayon et gomme : restent dans la zone où le trait commence', () {
    final blank = _split();
    expect(zoneMask(blank, 5, 5, 2, 2), isNull, reason: 'sur le trait');
    final mask = zoneMask(blank, 5, 5, 0, 2)!;
    final pixels = Uint8List.fromList(blank);
    paintStroke(
      pixels,
      mask,
      5,
      5,
      const [Offset(0, 2), Offset(4, 2)],
      1,
      const Color(0xFFFF0000),
    );
    int red(int x, int y) => pixels[(y * 5 + x) * 4];
    int green(int x, int y) => pixels[(y * 5 + x) * 4 + 1];
    expect((red(1, 2), green(1, 2)), (255, 0), reason: 'colorié');
    expect(red(2, 2), lessThan(50), reason: 'le contour reste noir');
    expect((red(3, 2), green(3, 2)), (255, 255), reason: 'pas de débord');
    eraseZone(pixels, blank, mask);
    expect(pixels, blank);
  });

  test('pages : un thème et une légende pour « Comme le modèle »', () {
    final cat = coloringPageById('chat')!;
    expect(cat.theme, ColoringTheme.animals);
    for (final page in coloringPages) {
      expect(page.legend, isNotEmpty, reason: page.id);
    }
  });

  test('dessin enlevé du frigo : gardé pour le parent', () {
    final drawing = Drawing(
      id: 'd1',
      image: 'data:image/png;base64,AA==',
      kind: Drawing.kindFree,
      createdAt: DateTime(2026, 12, 7),
      offFridge: true,
    );
    final map = drawing.toMap();
    expect(map['horsFrigo'], isTrue);
    expect(Drawing.fromMap('d1', map).offFridge, isTrue);
    expect(Drawing.fromMap('d1', {'type': 'libre'}).offFridge, isFalse);
  });

  test('coloriage gardé : se relit tel quel', () {
    final draft = ColoringDraft(
      page: 'chat',
      png: Uint8List.fromList([1, 2, 3]),
      seconds: 42,
    );
    final back = ColoringDraft.decode(draft.encode())!;
    expect(back.page, 'chat');
    expect(back.png, [1, 2, 3]);
    expect(back.seconds, 42);
    expect(ColoringDraft.decode('pas du json'), isNull);
  });

  test('coloriage avec les numéros : chaque zone a une couleur', () {
    for (final page in coloringPages) {
      expect(page.zones, isNotEmpty, reason: page.id);
      for (final zone in page.zones) {
        expect(
          zone.n,
          inInclusiveRange(1, page.legend.length),
          reason: page.id,
        );
        expect(zone.x, inInclusiveRange(0, coloringSize));
        expect(zone.y, inInclusiveRange(0, coloringSize));
      }
    }
  });
}
