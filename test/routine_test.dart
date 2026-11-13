import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/routines_data.dart';

void main() {
  test('Une routine relue depuis Firestore garde ses étapes dans l\'ordre', () {
    final copy = Routine.fromMap('abc', morningRoutine.toMap());

    expect(copy.id, 'abc');
    expect(copy.name, 'Matin');
    expect(copy.moment, 'matin');
    expect(
      copy.steps.map((step) => step.pictogramId),
      morningRoutine.steps.map((step) => step.pictogramId),
    );
    expect(copy.totalMinutes, 50);
  });

  test('Chaque étape de la routine « Matin » est un pictogramme de base', () {
    final baseIds = pictograms.map((pictogram) => pictogram.id).toSet();

    for (final step in morningRoutine.steps) {
      expect(baseIds, contains(step.pictogramId));
    }
  });

  test("l'avancement du jour est relu, celui d'un autre jour ignoré", () {
    final today = DateTime(2026, 11, 13, 9);
    final routine = Routine.fromMap('r', {
      'name': 'Matin',
      'moment': 'matin',
      'steps': [
        {'pictogramId': 'a', 'durationMinutes': 5},
        {'pictogramId': 'b', 'durationMinutes': 5},
        {'pictogramId': 'c', 'durationMinutes': 5},
      ],
      'avancement': {'date': '2026-11-13', 'etapes': 2},
    });
    expect(routine.stepsDoneOn(today), 2);
    expect(routine.stepsDoneOn(DateTime(2026, 11, 14)), 0);
    expect(routine.toMap()['avancement'], {'date': '2026-11-13', 'etapes': 2});
  });
}
