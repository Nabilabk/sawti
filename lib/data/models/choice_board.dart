/// Un tableau préparé par le parent :
/// - « Je choisis » : 2 à 4 options (goûter, jeu, activité) ;
/// - « D'abord / Ensuite » ([isFirstThen]) : une tâche, puis 1 à 4
///   récompenses parmi lesquelles l'enfant choisit.
///
/// Stocké dans `parents/{parentId}/children/{childId}/choiceBoards/{id}`.
class ChoiceBoard {
  const ChoiceBoard({
    required this.id,
    required this.optionIds,
    required this.createdAt,
    this.firstId = '',
  });

  static const int minOptions = 2;
  static const int maxOptions = 4;

  /// Vide pour un tableau pas encore enregistré.
  final String id;

  /// Les pictogrammes proposés, dans l'ordre.
  final List<String> optionIds;
  final DateTime createdAt;

  /// La tâche « D'abord » ; vide pour un tableau « Je choisis ».
  final String firstId;

  bool get isFirstThen => firstId.isNotEmpty;

  bool get isValid =>
      optionIds.length >= (isFirstThen ? 1 : minOptions) &&
      optionIds.length <= maxOptions;

  ChoiceBoard copyWith({String? id, List<String>? optionIds}) => ChoiceBoard(
    id: id ?? this.id,
    optionIds: optionIds ?? this.optionIds,
    createdAt: createdAt,
    firstId: firstId,
  );

  /// Pour Firestore et pour le cache Hive (date en millisecondes).
  Map<String, dynamic> toMap() => {
    'options': optionIds,
    if (firstId.isNotEmpty) 'dabord': firstId,
    'creeLe': createdAt.millisecondsSinceEpoch,
  };

  factory ChoiceBoard.fromMap(String id, Map<dynamic, dynamic> map) {
    final created = map['creeLe'];
    return ChoiceBoard(
      id: id,
      optionIds: [for (final o in map['options'] as List? ?? const []) '$o'],
      firstId: map['dabord'] as String? ?? '',
      createdAt: created is num
          ? DateTime.fromMillisecondsSinceEpoch(created.toInt())
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Un choix fait par l'enfant, dans
/// `parents/{parentId}/children/{childId}/choices/{id}`.
class ChoiceRecord {
  const ChoiceRecord({
    required this.id,
    required this.boardId,
    required this.pictogramId,
    required this.date,
  });

  final String id;
  final String boardId;
  final String pictogramId;
  final DateTime date;

  Map<String, dynamic> toMap() => {
    'tableau': boardId,
    'pictogramme': pictogramId,
    'date': date.millisecondsSinceEpoch,
  };

  factory ChoiceRecord.fromMap(String id, Map<dynamic, dynamic> map) {
    final date = map['date'];
    return ChoiceRecord(
      id: id,
      boardId: map['tableau'] as String? ?? '',
      pictogramId: map['pictogramme'] as String? ?? '',
      date: date is num
          ? DateTime.fromMillisecondsSinceEpoch(date.toInt())
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Les choix préférés de l'enfant : pictogramme → nombre de fois choisi,
/// du plus choisi au moins choisi.
List<MapEntry<String, int>> favoriteChoices(List<ChoiceRecord> history) {
  final counts = <String, int>{};
  for (final choice in history) {
    counts[choice.pictogramId] = (counts[choice.pictogramId] ?? 0) + 1;
  }
  return counts.entries.toList()..sort((a, b) {
    final byCount = b.value.compareTo(a.value);
    return byCount != 0 ? byCount : a.key.compareTo(b.key);
  });
}
