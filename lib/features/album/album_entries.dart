import '../../data/models/badge.dart';
import '../../data/models/drawing.dart';
import '../../data/models/progress.dart';
import '../../data/seed/badges.dart';
import 'badge_rules.dart';

/// Ce qu'on trouve dans « Mon album », dans l'ordre d'une journée.
enum AlbumKind { badge, drawing, sentence, number, letter, routine }

/// Un souvenir.
class AlbumEntry {
  const AlbumEntry({
    required this.kind,
    required this.date,
    this.label = '',
    this.drawing,
    this.badge,
  });

  final AlbumKind kind;
  final DateTime date;

  /// Nom de la routine, phrase (en français), nombre ou lettre.
  final String label;
  final Drawing? drawing;
  final BadgeSeed? badge;
}

/// Les souvenirs d'une journée.
class AlbumDay {
  const AlbumDay(this.day, this.entries);

  final DateTime day;
  final List<AlbumEntry> entries;

  List<AlbumEntry> of(AlbumKind kind) => [
    for (final entry in entries)
      if (entry.kind == kind) entry,
  ];
}

/// La frise de l'album, du jour le plus récent au plus ancien : badges,
/// dessins, phrases dites pour la **première** fois, nombres et lettres
/// maîtrisés, routines finies (une fois par jour chacune).
///
/// [from] : seulement à partir de ce jour.
List<AlbumDay> buildAlbum({
  required List<Progress> progress,
  required List<Drawing> drawings,
  required List<ChildBadge> earned,
  DateTime? from,
}) {
  final ordered = [...progress]..sort((a, b) => a.date.compareTo(b.date));
  final entries = <AlbumEntry>[
    for (final badge in earned)
      if (badgeById(badge.id) case final seed?)
        AlbumEntry(kind: AlbumKind.badge, date: badge.earnedAt, badge: seed),
    for (final drawing in drawings)
      AlbumEntry(
        kind: AlbumKind.drawing,
        date: drawing.createdAt,
        drawing: drawing,
      ),
    for (final MapEntry(:key, :value) in numbersMastered(ordered).entries)
      AlbumEntry(kind: AlbumKind.number, date: value, label: '$key'),
    for (final MapEntry(:key, :value) in lettersMastered(ordered).entries)
      AlbumEntry(kind: AlbumKind.letter, date: value, label: key),
  ];

  final sentences = <String>{};
  final routines = <String>{};
  for (final p in ordered) {
    if (p.name.trim().isEmpty) continue;
    if (p.isSentence && sentences.add(p.name.trim().toLowerCase())) {
      entries.add(
        AlbumEntry(kind: AlbumKind.sentence, date: p.date, label: p.name),
      );
    }
    if (p.isRoutine && routines.add('${_day(p.date)}|${p.name}')) {
      entries.add(
        AlbumEntry(kind: AlbumKind.routine, date: p.date, label: p.name),
      );
    }
  }

  final days = <DateTime, List<AlbumEntry>>{};
  for (final entry in entries) {
    if (from != null && entry.date.isBefore(from)) continue;
    days.putIfAbsent(_day(entry.date), () => []).add(entry);
  }
  final sortedDays = days.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final day in sortedDays)
      AlbumDay(
        day,
        days[day]!..sort((a, b) {
          final byKind = a.kind.index.compareTo(b.kind.index);
          return byKind != 0 ? byKind : a.date.compareTo(b.date);
        }),
      ),
  ];
}

DateTime _day(DateTime date) => DateTime(date.year, date.month, date.day);
