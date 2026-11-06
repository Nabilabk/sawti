import '../../data/models/routine.dart';

/// Routine « Matin » écrite en dur, en attendant que les routines
/// viennent de Firestore (partie de Nabila).
const Routine sampleRoutine = Routine(
  id: 'matin',
  name: 'Matin',
  moment: 'matin',
  steps: [
    RoutineStep(pictogramId: 'toilettes', durationMinutes: 5),
    RoutineStep(pictogramId: 'manger', durationMinutes: 15),
    RoutineStep(pictogramId: 'boire', durationMinutes: 5),
    RoutineStep(pictogramId: 'jouer', durationMinutes: 10),
    RoutineStep(pictogramId: 'ecole', durationMinutes: 5),
  ],
);
