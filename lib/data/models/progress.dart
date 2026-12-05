import 'package:cloud_firestore/cloud_firestore.dart';

/// Les types d'activité qui donnent des étoiles.
const String progressTypeRoutine = 'routine';
const String progressTypeGame = 'jeu';

/// Une partie d'un jeu de l'espace « Compter ». C'est aussi un jeu
/// ([Progress.isGame]) : niveaux, scores et étoiles comme les autres.
const String progressTypeCounting = 'compter';

/// Une partie d'un jeu de l'espace « Lettres » (aussi un jeu).
const String progressTypeLetters = 'lettres';

/// Une partie de « Range les mots » (aussi un jeu).
const String progressTypeSentenceGame = 'phrase-jeu';

/// Une histoire sociale lue jusqu'à la dernière page.
const String progressTypeStory = 'histoire';

/// Une phrase construite dans « Parler » et lue en entier ([Progress.name]
/// = texte de la phrase). Sans étoile : elle compte les phrases par jour.
const String progressTypeSentence = 'phrase';

/// Un dessin terminé (« J'ai fini ») : 1 étoile. [Progress.name] =
/// `libre` ou `coloriage:{page}`.
const String progressTypeDrawing = 'dessin';

/// Étoiles bonus d'un objectif de la semaine atteint ([Progress.name] =
/// type et cible de l'objectif, par exemple `routine:Matin`).
const String progressTypeBonus = 'bonus';

/// Une activité terminée par l'enfant (une routine, une partie de jeu ou
/// une histoire lue jusqu'au bout).
/// Stockée dans Firestore sous
/// `parents/{parentId}/children/{childId}/progress/{id}`.
class Progress {
  const Progress({
    required this.id,
    required this.type,
    required this.name,
    required this.score,
    required this.stars,
    required this.date,
    this.durationSeconds = 0,
    this.level = 0,
    this.found = const [],
    this.missed = const [],
  });

  /// Vide pour une activité pas encore enregistrée.
  final String id;

  /// [progressTypeRoutine], [progressTypeGame], [progressTypeStory] ou
  /// [progressTypeBonus].
  final String type;

  /// Nom de la routine, du jeu ou titre de l'histoire, par exemple `Matin`
  /// ou `emotions`.
  final String name;

  /// Bonnes réponses sur 10 pour un jeu ; 0 pour une routine.
  final int score;

  /// Étoiles gagnées, de 1 à 3.
  final int stars;

  final DateTime date;

  /// Temps passé sur l'activité, en secondes (0 si inconnu).
  final int durationSeconds;

  /// Niveau joué, de 1 à 3, pour un jeu (champ `niveau`, 0 si inconnu).
  final int level;

  /// Jeu des émotions : les émotions trouvées du premier coup (champ
  /// `trouves`) et celles ratées au moins une fois (champ `rates`), une
  /// entrée par question. Vides pour les autres activités.
  final List<String> found;
  final List<String> missed;

  bool get isRoutine => type == progressTypeRoutine;
  bool get isGame =>
      type == progressTypeGame ||
      isCounting ||
      isLetters ||
      type == progressTypeSentenceGame;
  bool get isCounting => type == progressTypeCounting;
  bool get isLetters => type == progressTypeLetters;
  bool get isStory => type == progressTypeStory;
  bool get isBonus => type == progressTypeBonus;
  bool get isSentence => type == progressTypeSentence;
  bool get isDrawing => type == progressTypeDrawing;

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'nom': name,
      'score': score,
      'etoiles': stars,
      'date': Timestamp.fromDate(date),
      'duree': durationSeconds,
      if (level > 0) 'niveau': level,
      if (found.isNotEmpty) 'trouves': found,
      if (missed.isNotEmpty) 'rates': missed,
    };
  }

  factory Progress.fromMap(String id, Map<String, dynamic> map) {
    final date = map['date'];
    return Progress(
      id: id,
      type: map['type'] as String? ?? progressTypeRoutine,
      name: map['nom'] as String? ?? '',
      score: (map['score'] as num?)?.toInt() ?? 0,
      stars: (map['etoiles'] as num?)?.toInt() ?? 0,
      durationSeconds: (map['duree'] as num?)?.toInt() ?? 0,
      level: (map['niveau'] as num?)?.toInt() ?? 0,
      found: _strings(map['trouves']),
      missed: _strings(map['rates']),
      date: date is Timestamp
          ? date.toDate()
          : date is DateTime
          ? date
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  static List<String> _strings(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];
}
