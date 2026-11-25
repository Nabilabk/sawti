import 'package:cloud_firestore/cloud_firestore.dart';

/// Un événement de l'agenda de la semaine (médecin, anniversaire,
/// sortie...). Stocké dans Firestore sous
/// `parents/{parentId}/children/{childId}/events/{id}`.
class AgendaEvent {
  const AgendaEvent({
    required this.id,
    required this.day,
    required this.titleFr,
    required this.titleAr,
    this.time = '',
    this.pictogram = '',
    this.storyId = '',
  });

  /// Vide pour un événement pas encore enregistré.
  final String id;

  /// Le jour, à minuit (champ `date`, avec l'heure si elle est connue).
  final DateTime day;

  /// Heure `14:30`, ou vide pour toute la journée (champ `heure`).
  final String time;

  /// Titre en français et en arabe (champs `titreFr`, `titreAr`).
  final String titleFr;
  final String titleAr;

  /// Image du pictogramme (`assets/...`, `data:...` ou `https://...`), ou
  /// vide (champ `pictogramme`).
  final String pictogram;

  /// Histoire sociale à lire avant l'événement, ou vide (champ `storyId`).
  final String storyId;

  /// Le titre dans [language] ; l'autre langue s'il est vide.
  String title(String language) {
    final main = language == 'ar' ? titleAr : titleFr;
    if (main.trim().isNotEmpty) return main;
    return language == 'ar' ? titleFr : titleAr;
  }

  ({int hour, int minute})? get hourMinute {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time);
    if (match == null) return null;
    return (
      hour: int.parse(match.group(1)!),
      minute: int.parse(match.group(2)!),
    );
  }

  /// Le moment de l'événement (minuit s'il n'a pas d'heure).
  DateTime get start {
    final hm = hourMinute;
    return DateTime(
      day.year,
      day.month,
      day.day,
      hm?.hour ?? 0,
      hm?.minute ?? 0,
    );
  }

  /// Le rappel au parent : la veille à 18 h.
  DateTime get reminderAt => DateTime(day.year, day.month, day.day - 1, 18);

  AgendaEvent copyWith({
    String? id,
    DateTime? day,
    String? time,
    String? titleFr,
    String? titleAr,
    String? pictogram,
    String? storyId,
  }) {
    return AgendaEvent(
      id: id ?? this.id,
      day: day ?? this.day,
      time: time ?? this.time,
      titleFr: titleFr ?? this.titleFr,
      titleAr: titleAr ?? this.titleAr,
      pictogram: pictogram ?? this.pictogram,
      storyId: storyId ?? this.storyId,
    );
  }

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(start),
      'heure': time,
      'titreFr': titleFr,
      'titreAr': titleAr,
      'pictogramme': pictogram,
      'storyId': storyId,
    };
  }

  factory AgendaEvent.fromMap(String id, Map<String, dynamic> map) {
    final date = map['date'];
    final moment = date is Timestamp
        ? date.toDate()
        : DateTime.fromMillisecondsSinceEpoch(0);
    return AgendaEvent(
      id: id,
      day: DateTime(moment.year, moment.month, moment.day),
      time: map['heure'] as String? ?? '',
      titleFr: map['titreFr'] as String? ?? '',
      titleAr: map['titreAr'] as String? ?? '',
      pictogram: map['pictogramme'] as String? ?? '',
      storyId: map['storyId'] as String? ?? '',
    );
  }
}

/// Le lundi à minuit de la semaine qui contient [day].
DateTime mondayOf(DateTime day) {
  final date = DateTime(day.year, day.month, day.day);
  return DateTime(date.year, date.month, date.day - (date.weekday - 1));
}

/// Les événements de [events] le jour [day], par heure (ceux de toute la
/// journée d'abord).
List<AgendaEvent> eventsOn(List<AgendaEvent> events, DateTime day) {
  return [
    for (final event in events)
      if (event.day.year == day.year &&
          event.day.month == day.month &&
          event.day.day == day.day)
        event,
  ]..sort((a, b) => a.start.compareTo(b.start));
}
