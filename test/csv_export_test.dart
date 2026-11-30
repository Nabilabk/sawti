import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/features/progress/csv_export.dart';
import 'package:autism_app/features/therapist/week_compare.dart';

Progress _p(String type, DateTime date, {int stars = 1, String name = 'x'}) =>
    Progress(
      id: '$type$date',
      type: type,
      name: name,
      score: 7,
      stars: stars,
      date: date,
    );

void main() {
  final today = DateTime(2026, 12, 4, 10); // vendredi
  final all = [
    _p(progressTypeRoutine, DateTime(2026, 12, 1, 8)),
    _p(progressTypeGame, DateTime(2026, 11, 25, 17), stars: 3),
    _p(progressTypeRoutine, DateTime(2026, 11, 24, 8)),
    _p(progressTypeDrawing, DateTime(2026, 10, 1, 9)),
  ];

  test('périodes : cette semaine, semaine dernière, tout', () {
    final thisWeek = periodRange(ExportPeriod.thisWeek, today)!;
    expect(thisWeek.start, DateTime(2026, 11, 30));
    expect(thisWeek.end, DateTime(2026, 12, 5));
    final lastWeek = periodRange(ExportPeriod.lastWeek, today)!;
    expect(lastWeek.start, DateTime(2026, 11, 23));
    expect(lastWeek.end, DateTime(2026, 11, 30));
    expect(periodRange(ExportPeriod.all, today), isNull);
  });

  test('filtre par période et par type, du plus ancien au plus récent', () {
    final lastWeek = filterProgress(
      all,
      range: periodRange(ExportPeriod.lastWeek, today),
      types: {progressTypeRoutine, progressTypeGame},
    );
    expect([for (final p in lastWeek) p.date.day], [24, 25]);
    final drawings = filterProgress(all, types: {progressTypeDrawing});
    expect(drawings, hasLength(1));
  });

  test(
    'fichier pour Excel : BOM UTF-8, point-virgule, une ligne par activité',
    () {
      final bytes = progressCsvBytes(
        filterProgress(all, types: {progressTypeRoutine}),
      );
      expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
      final text = utf8.decode(bytes.skip(3).toList());
      final lines = text.trim().split('\r\n');
      expect(lines, hasLength(3)); // en-tête + 2 routines
      expect(lines[1], startsWith('2026-11-24 08:00;'));
      expect(lines[1].split(';'), hasLength(5));
    },
  );

  test('comparaison de la semaine en cours avec la précédente', () {
    final c = compareWeeks(all, today);
    expect(c.routines.value, 1);
    expect(c.routines.previous, 1);
    expect(c.games.delta, -1);
    expect(c.stars.value, 1);
    expect(c.stars.previous, 4);
  });
}
