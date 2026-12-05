import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/seed/letter_strokes.dart';
import 'package:autism_app/data/seed/letters.dart';
import 'package:autism_app/features/letters/trace.dart';
import 'package:autism_app/features/letters/trace_screen.dart';

/// Suit le trait comme un doigt : du premier au dernier point.
void _traceStroke(TraceProgress progress, TraceStroke stroke) {
  final points = stroke.points;
  progress.down(points.first);
  for (var i = 1; i < points.length; i++) {
    progress.move(points[i - 1], points[i]);
  }
  progress.up();
}

void main() {
  test('toutes les lettres et tous les chiffres ont un tracé', () {
    for (final glyph in [
      for (final l in frenchLetters) l.letter,
      for (final l in arabicLetters) l.letter,
      ...traceDigits,
    ]) {
      final trace = TraceGlyph.of(glyph);
      expect(trace, isNotNull, reason: glyph);
      for (final stroke in trace!.strokes) {
        for (final p in stroke.points) {
          expect(p.dx, inInclusiveRange(0, 100), reason: glyph);
          expect(p.dy, inInclusiveRange(0, 100), reason: glyph);
        }
      }
    }
  });

  test('suivre chaque trait dans le bon sens termine la lettre', () {
    for (final glyph in letterStrokes.keys) {
      final progress = TraceProgress(TraceGlyph.of(glyph)!);
      for (final stroke in progress.glyph.strokes) {
        _traceStroke(progress, stroke);
      }
      expect(progress.done, isTrue, reason: glyph);
    }
  });

  test('tracer à l’envers ne compte pas', () {
    final progress = TraceProgress(TraceGlyph.of('L')!);
    final points = progress.glyph.strokes.first.points.reversed.toList();
    progress.down(points.first);
    for (var i = 1; i < points.length; i++) {
      progress.move(points[i - 1], points[i]);
    }
    expect(progress.done, isFalse);
    expect(progress.point, 0);
  });

  test('doigt un peu à côté : accepté (tolérance large)', () {
    final progress = TraceProgress(TraceGlyph.of('I')!);
    const shift = Offset(9, 0);
    final points = progress.glyph.strokes.first.points;
    progress.down(points.first + shift);
    for (var i = 1; i < points.length; i++) {
      progress.move(points[i - 1] + shift, points[i] + shift);
    }
    expect(progress.done, isTrue);
  });

  test('loin du trait : rien ne se passe', () {
    final progress = TraceProgress(TraceGlyph.of('I')!);
    expect(progress.down(const Offset(90, 50)), isFalse);
    progress.move(const Offset(90, 50), const Offset(90, 90));
    expect(progress.point, 0);
  });

  test('un geste rapide (deux points d’un coup) avance quand même', () {
    final progress = TraceProgress(TraceGlyph.of('I')!);
    final points = progress.glyph.strokes.first.points;
    progress.down(points.first);
    progress.move(points.first, points.last);
    expect(progress.done, isTrue);
  });

  testWidgets('planche de toutes les lettres (build/screenshots)', (
    tester,
  ) async {
    if (Platform.environment['SAWTI_SCREENSHOTS'] != '1') return;
    final glyphs = letterStrokes.keys.toList();
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1100, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: Colors.white,
            child: Wrap(
              children: [
                for (final glyph in glyphs)
                  SizedBox.square(
                    dimension: 84,
                    child: CustomPaint(
                      painter: TracePainter(
                        progress: TraceProgress(TraceGlyph.of(glyph)!),
                        trail: const [],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/screenshots/traces.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  });
}
