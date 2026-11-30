import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/drawing.dart';
import 'package:autism_app/features/drawing/coloring_pages.dart';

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
}
