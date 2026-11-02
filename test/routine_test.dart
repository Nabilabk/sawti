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
}
