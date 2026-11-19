import 'package:cloud_firestore/cloud_firestore.dart';

/// Les cinq humeurs du check-in, avec les valeurs exactes du plan.
const String moodContent = 'content';
const String moodTriste = 'triste';
const String moodColere = 'colere';
const String moodPeur = 'peur';
const String moodFatigue = 'fatigue';

const List<String> moodValues = [
  moodContent,
  moodTriste,
  moodColere,
  moodPeur,
  moodFatigue,
];

/// Les humeurs pour lesquelles on propose doucement le coin calme.
const List<String> moodsNeedingCalm = [moodTriste, moodColere, moodPeur];

/// L'humeur d'une journée, stockée dans Firestore sous
/// `parents/{parentId}/children/{childId}/moods/{date}`.
class Mood {
  const Mood({required this.date, required this.mood, required this.time});

  /// Jour au format `2026-11-19` : c'est aussi le nom du document.
  final String date;

  /// Une des valeurs de [moodValues].
  final String mood;

  /// Heure à laquelle l'enfant a répondu.
  final DateTime time;

  bool get needsCalm => moodsNeedingCalm.contains(mood);

  /// La date n'est pas stockée dans le document : c'est son nom.
  Map<String, dynamic> toMap() => {
        'humeur': mood,
        'heure': Timestamp.fromDate(time),
      };

  factory Mood.fromMap(String date, Map<String, dynamic> map) {
    final time = map['heure'];
    return Mood(
      date: date,
      mood: map['humeur'] as String? ?? moodContent,
      time: time is Timestamp
          ? time.toDate()
          : time is DateTime
              ? time
              : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  /// Le nom du document d'un jour : `2026-11-19`.
  static String dateKey(DateTime day) {
    final month = day.month.toString().padLeft(2, '0');
    final dayOfMonth = day.day.toString().padLeft(2, '0');
    return '${day.year}-$month-$dayOfMonth';
  }
}