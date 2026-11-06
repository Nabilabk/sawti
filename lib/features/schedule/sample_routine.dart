import '../../data/models/routine.dart';

/// Routine « Matin » écrite en dur, en attendant que les routines
/// viennent de Firestore (partie de Nabila).
const Routine sampleRoutine = Routine(
  id: 'matin',
  name: 'Matin',
  steps: [
    RoutineStep(label: 'toilettes', labelAr: 'المرحاض', image: 'assets/pictograms/toilettes.png'),
    RoutineStep(label: 'manger', labelAr: 'أكل', image: 'assets/pictograms/manger.png'),
    RoutineStep(label: 'boire', labelAr: 'شرب', image: 'assets/pictograms/boire.png'),
    RoutineStep(label: 'jouer', labelAr: 'لعب', image: 'assets/pictograms/jouer.png'),
    RoutineStep(label: 'école', labelAr: 'المدرسة', image: 'assets/pictograms/ecole.png'),
  ],
);