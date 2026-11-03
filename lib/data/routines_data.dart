import 'models/routine.dart';

/// La routine d'exemple créée avec chaque enfant. Ses étapes sont des
/// pictogrammes de base (voir pictograms_data.dart).
const Routine morningRoutine = Routine(
  id: '',
  name: 'Matin',
  moment: 'matin',
  steps: [
    RoutineStep(pictogramId: 'reveil', durationMinutes: 5),
    RoutineStep(pictogramId: 'toilettes', durationMinutes: 5),
    RoutineStep(pictogramId: 'se_laver', durationMinutes: 5),
    RoutineStep(pictogramId: 's_habiller', durationMinutes: 10),
    RoutineStep(pictogramId: 'petit_dejeuner', durationMinutes: 15),
    RoutineStep(pictogramId: 'se_brosser_les_dents', durationMinutes: 5),
    RoutineStep(pictogramId: 'cartable', durationMinutes: 5),
  ],
);
