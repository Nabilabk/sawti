import 'progress.dart';

/// Les types d'objectif : les mêmes valeurs que les types de progrès, pour
/// qu'une activité retrouve directement ses objectifs.
const String goalTypeRoutine = progressTypeRoutine;
const String goalTypeGame = progressTypeGame;
const String goalTypeStory = progressTypeStory;
const String goalTypeCounting = progressTypeCounting;
const String goalTypeLetters = progressTypeLetters;

/// « Remets dans l'ordre » : une partie du jeu `sequence` (type `jeu`).
const String goalTypeSequence = 'sequence';

const List<String> goalTypes = [
  goalTypeRoutine,
  goalTypeGame,
  goalTypeStory,
  goalTypeCounting,
  goalTypeLetters,
  goalTypeSequence,
];

/// Étoiles bonus quand un objectif est atteint.
const int goalBonusStars = 3;

/// Un objectif de la semaine, par exemple « 5 fois la routine Matin ».
/// Rangé dans la liste `objectifs` du document
/// `parents/{parentId}/children/{childId}/goals/{semaine}`.
class Goal {
  const Goal({
    required this.id,
    required this.type,
    required this.target,
    required this.count,
    this.done = 0,
    this.authorId = '',
  });

  /// Identifiant dans la liste (pour modifier ou supprimer).
  final String id;

  /// [goalTypeRoutine], [goalTypeGame], [goalTypeStory] ou
  /// [goalTypeCounting].
  final String type;

  /// Nom de la routine, id du jeu ou titre de l'histoire (champ `cible`).
  /// Vide : n'importe laquelle.
  final String target;

  /// Nombre visé dans la semaine (champ `nombre`).
  final int count;

  /// Nombre fait (champ `fait`), augmenté à chaque activité qui
  /// correspond.
  final int done;

  /// Uid de celui qui a fixé l'objectif (parent ou thérapeute).
  final String authorId;

  bool get reached => done >= count;
  double get ratio => count <= 0 ? 0 : (done / count).clamp(0.0, 1.0);

  /// Vrai si l'activité [progress] fait avancer cet objectif.
  bool matches(Progress progress) => switch (type) {
    goalTypeSequence =>
      progress.type == progressTypeGame && progress.name == goalTypeSequence,
    // « Range les mots » est un jeu, enregistré à part (`phrase-jeu`).
    goalTypeGame =>
      (progress.type == progressTypeGame ||
              progress.type == progressTypeSentenceGame) &&
          (target.isEmpty || target == progress.name),
    _ => progress.type == type && (target.isEmpty || target == progress.name),
  };

  Goal copyWith({String? type, String? target, int? count, int? done}) {
    return Goal(
      id: id,
      type: type ?? this.type,
      target: target ?? this.target,
      count: count ?? this.count,
      done: done ?? this.done,
      authorId: authorId,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'cible': target,
      'nombre': count,
      'fait': done,
      if (authorId.isNotEmpty) 'auteurId': authorId,
    };
  }

  factory Goal.fromMap(Map<String, dynamic> map) {
    return Goal(
      id: map['id'] as String? ?? '',
      type: map['type'] as String? ?? goalTypeRoutine,
      target: map['cible'] as String? ?? '',
      count: (map['nombre'] as num?)?.toInt() ?? 1,
      done: (map['fait'] as num?)?.toInt() ?? 0,
      authorId: map['auteurId'] as String? ?? '',
    );
  }
}

/// Résultat de [applyProgressToGoals] : la nouvelle liste et les
/// objectifs qui viennent d'être atteints.
typedef GoalsUpdate = ({List<Goal> goals, List<Goal> reached, bool changed});

/// Fait avancer d'un cran chaque objectif de [goals] qui correspond à
/// l'activité [progress]. Un objectif déjà atteint ne bouge plus (le
/// bonus n'est donné qu'une fois).
GoalsUpdate applyProgressToGoals(List<Goal> goals, Progress progress) {
  final reached = <Goal>[];
  var changed = false;
  final updated = [
    for (final goal in goals)
      if (!goal.reached && goal.matches(progress))
        () {
          changed = true;
          final next = goal.copyWith(done: goal.done + 1);
          if (next.reached) reached.add(next);
          return next;
        }()
      else
        goal,
  ];
  return (goals: updated, reached: reached, changed: changed);
}
