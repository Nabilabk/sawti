/// Les moments de la journée : la clé stockée et le texte affiché.
const Map<String, String> routineMoments = {
  'matin': 'Matin',
  'apres-midi': 'Après-midi',
  'soir': 'Soir',
};

/// Une étape d'une routine : un pictogramme de l'enfant, sa durée, et
/// éventuellement une histoire à lire avant de commencer.
class RoutineStep {
  const RoutineStep({
    required this.pictogramId,
    required this.durationMinutes,
    this.storyId = '',
  });

  /// Id d'un document de `children/{childId}/pictograms`.
  final String pictogramId;
  final int durationMinutes;

  /// Id d'un document de `children/{childId}/stories`, ou vide.
  final String storyId;

  bool get hasStory => storyId.isNotEmpty;

  Map<String, dynamic> toMap() {
    return {
      'pictogramId': pictogramId,
      'durationMinutes': durationMinutes,
      if (storyId.isNotEmpty) 'storyId': storyId,
    };
  }

  factory RoutineStep.fromMap(Map<String, dynamic> map) {
    return RoutineStep(
      pictogramId: map['pictogramId'] as String? ?? '',
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 5,
      storyId: map['storyId'] as String? ?? '',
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
    this.rewardIds = const [],
    this.progressDate = '',
    this.progressSteps = 0,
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

  /// Récompenses proposées à la fin (« D'abord » la routine, « Ensuite »
  /// la récompense que l'enfant choisit) : ids de pictogrammes, 4 au plus.
  /// Champ `recompenses` dans Firestore.
  final List<String> rewardIds;

  static const int maxRewards = 4;

  /// Jour (`AAAA-MM-JJ`) et nombre d'étapes faites ce jour-là : champ
  /// `avancement` dans Firestore. Gardé en ligne pour ne pas repartir de
  /// zéro quand l'app est fermée puis rouverte (ou sur un autre appareil).
  final String progressDate;
  final int progressSteps;

  /// Étapes faites aujourd'hui (0 si l'avancement date d'un autre jour).
  int stepsDoneOn(DateTime day) => progressDate == routineDay(day)
      ? progressSteps.clamp(0, steps.length)
      : 0;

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
      if (rewardIds.isNotEmpty) 'recompenses': rewardIds,
      if (progressDate.isNotEmpty)
        'avancement': {'date': progressDate, 'etapes': progressSteps},
    };
  }

  factory Routine.fromMap(String id, Map<String, dynamic> map) {
    final steps = map['steps'] as List<dynamic>? ?? const [];
    final progress = map['avancement'];
    return Routine(
      id: id,
      name: map['name'] as String? ?? '',
      moment: map['moment'] as String? ?? 'matin',
      steps: [
        for (final step in steps)
          RoutineStep.fromMap(Map<String, dynamic>.from(step as Map)),
      ],
      reminder: map['rappel'] as String?,
      rewardIds: [
        for (final id in map['recompenses'] as List? ?? const []) '$id',
      ],
      progressDate: progress is Map ? progress['date'] as String? ?? '' : '',
      progressSteps: progress is Map
          ? (progress['etapes'] as num?)?.toInt() ?? 0
          : 0,
    );
  }
}

/// Un jour au format `AAAA-MM-JJ` (clé de l'avancement d'une routine).
String routineDay(DateTime day) =>
    '${day.year}-${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';
