import 'package:cloud_firestore/cloud_firestore.dart';

import 'mood.dart';

/// Valeur du champ `type` des niveaux du thermomètre dans `moods`.
const String thermometerType = 'thermometre';

/// Début du nom des documents du thermomètre dans `moods`
/// (les humeurs du check-in, elles, ont pour nom la date du jour).
const String thermometerDocPrefix = 'thermo_';

/// Un niveau du thermomètre des émotions (1 = calme … 5 = très fâché),
/// stocké dans `parents/{parentId}/children/{childId}/moods/thermo_{ms}`.
/// L'enfant peut l'utiliser plusieurs fois par jour.
class EmotionLevel {
  const EmotionLevel({
    required this.id,
    required this.level,
    required this.time,
  });

  final String id;

  /// De 1 (calme, vert) à 5 (très fâché, rouge).
  final int level;

  /// Heure à laquelle l'enfant a touché son niveau.
  final DateTime time;

  /// Niveaux 4 et 5 : on propose les stratégies du parent.
  bool get needsHelp => level >= 4;

  Map<String, dynamic> toMap() => {
    'type': thermometerType,
    'niveau': level,
    'heure': Timestamp.fromDate(time),
    'jour': Mood.dateKey(time),
  };

  factory EmotionLevel.fromMap(String id, Map<String, dynamic> map) {
    final time = map['heure'];
    final level = map['niveau'];
    return EmotionLevel(
      id: id,
      level: level is int ? level.clamp(1, 5) : 1,
      time: time is Timestamp
          ? time.toDate()
          : time is DateTime
          ? time
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  /// `true` si ce document de `moods` est un niveau du thermomètre (et non
  /// l'humeur du jour).
  static bool isLevelDoc(String id, Map<String, dynamic> data) =>
      id.startsWith(thermometerDocPrefix) || data['type'] == thermometerType;
}
