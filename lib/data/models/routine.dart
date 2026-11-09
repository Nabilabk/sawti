/// Les moments de la journée : la clé stockée et le texte affiché.
const Map<String, String> routineMoments = {
  'matin': 'Matin',
  'apres-midi': 'Après-midi',
  'soir': 'Soir',
};

/// Une étape d'une routine : un pictogramme de l'enfant et sa durée.
class RoutineStep {
  const RoutineStep({
    required this.pictogramId,
    required this.durationMinutes,
  });

  /// Id d'un document de `children/{childId}/pictograms`.
  final String pictogramId;
  final int durationMinutes;

  Map<String, dynamic> toMap() {
    return {
      'pictogramId': pictogramId,
      'durationMinutes': durationMinutes,
    };
  }

  factory RoutineStep.fromMap(Map<String, dynamic> map) {
    return RoutineStep(
      pictogramId: map['pictogramId'] as String? ?? '',
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 5,
    );
  }
}

/// Une routine d'un enfant, par exemple « Matin ». Stockée dans Firestore
/// sous `parents/{parentId}/children/{childId}/routines/{id}`.
class Routine {
  const Routine({
    required this.id,
    required this.name,
    required this.moment,
    required this.steps,
    this.reminder,
  });

  /// Vide pour une routine pas encore enregistrée.
  final String id;
  final String name;

  /// Une clé de [routineMoments] : `matin`, `apres-midi` ou `soir`.
  final String moment;

  /// Les étapes, dans l'ordre.
  final List<RoutineStep> steps;

  /// Heure du rappel au parent, `HH:mm` (par exemple `07:30`), ou `null`
  /// pour aucun rappel. Champ `rappel` dans Firestore.
  final String? reminder;

  /// Durée totale, en minutes.
  int get totalMinutes =>
      steps.fold(0, (total, step) => total + step.durationMinutes);

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'moment': moment,
      'steps': [for (final step in steps) step.toMap()],
      if (reminder != null) 'rappel': reminder,
    };
  }

  factory Routine.fromMap(String id, Map<String, dynamic> map) {
    final steps = map['steps'] as List<dynamic>? ?? const [];
    return Routine(
      id: id,
      name: map['name'] as String? ?? '',
      moment: map['moment'] as String? ?? 'matin',
      steps: [
        for (final step in steps)
          RoutineStep.fromMap(Map<String, dynamic>.from(step as Map)),
      ],
      reminder: map['rappel'] as String?,
    );
  }
}
