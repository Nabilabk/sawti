/// Une étape d'une routine : une image et son mot.
class RoutineStep {
  const RoutineStep({
    required this.label,
    this.labelAr = '',
    required this.image,
  });

  /// Mot en français, par exemple `manger`.
  final String label;

  /// Mot en arabe (facultatif).
  final String labelAr;

  /// Chemin de l'image, par exemple `assets/pictograms/manger.png`.
  final String image;

  Map<String, dynamic> toMap() {
    return {
      'label': label,
      'labelAr': labelAr,
      'image': image,
    };
  }

  factory RoutineStep.fromMap(Map<String, dynamic> map) {
    return RoutineStep(
      label: map['label'] as String? ?? '',
      labelAr: map['labelAr'] as String? ?? '',
      image: map['image'] as String? ?? '',
    );
  }
}

/// Une routine (par exemple « Matin ») : des étapes dans l'ordre.
/// Stockée dans Firestore sous
/// `parents/{parentId}/children/{childId}/routines/{id}`.
class Routine {
  const Routine({
    required this.id,
    required this.name,
    required this.steps,
  });

  final String id;
  final String name;
  final List<RoutineStep> steps;

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'steps': steps.map((step) => step.toMap()).toList(),
    };
  }

  factory Routine.fromMap(String id, Map<String, dynamic> map) {
    final rawSteps = map['steps'] as List<dynamic>? ?? const [];
    return Routine(
      id: id,
      name: map['name'] as String? ?? '',
      steps: rawSteps
          .whereType<Map>()
          .map((step) => RoutineStep.fromMap(Map<String, dynamic>.from(step)))
          .toList(),
    );
  }
}