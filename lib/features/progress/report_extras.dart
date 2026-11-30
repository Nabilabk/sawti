import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../data/child_profile.dart';
import '../../data/models/child.dart';
import '../../data/models/counting_profile.dart';
import '../../data/models/goal.dart';
import '../../data/models/mood.dart';
import '../../data/models/note.dart';
import '../../data/models/progress.dart';
import '../../data/models/week_stats.dart';
import '../../data/repositories/goals_repository.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/stats_repository.dart';

/// Ce que le PDF enrichi ajoute au bilan de la semaine.
class ReportExtras {
  const ReportExtras({
    this.avatar,
    this.goals = const [],
    this.moods = const [],
    this.therapistNotes = const [],
    this.trend = const [],
    this.counting,
  });

  /// Image de l'avatar (PNG) ou de la photo de l'enfant, ou `null`.
  final Uint8List? avatar;
  final List<Goal> goals;

  /// Humeur de chaque jour, du lundi au dimanche (`null` = pas de
  /// réponse). Vide si inconnue.
  final List<Mood?> moods;

  /// Notes des thérapeutes de la semaine (les plus récentes d'abord).
  final List<Note> therapistNotes;

  /// Les 4 semaines qui finissent par celle du bilan (courbe).
  final List<WeekStats> trend;

  /// Nombres maîtrisés et à retravailler (section « Compter »).
  final CountingProfile? counting;
}

/// Les 4 lundis qui finissent par [week].
List<DateTime> lastFourWeeks(DateTime week) => StatsPeriod.month.mondays(week);

/// Rassemble ce qu'il faut pour le PDF enrichi de la semaine [week] de
/// l'enfant [key]. Chaque partie qui ne répond pas (sans Internet...) est
/// simplement laissée vide : le PDF se crée quand même.
Future<ReportExtras> loadReportExtras(
  WidgetRef ref, {
  required ChildKey key,
  required DateTime week,
  required List<Progress> all,
  Child? child,
}) async {
  Future<T> firstOf<T>(Stream<T> stream, T fallback) async {
    try {
      return await stream.first.timeout(const Duration(seconds: 6));
    } catch (error) {
      debugPrint('PDF enrichi : $error');
      return fallback;
    }
  }

  final end = DateTime(week.year, week.month, week.day + 7);
  bool inWeek(DateTime date) => !date.isBefore(week) && date.isBefore(end);

  final goalsRepository = ref.read(goalsRepositoryProvider(key.parentId));
  final notesRepository = ref.read(notesRepositoryProvider(key.parentId));
  final goals = goalsRepository == null
      ? const <Goal>[]
      : await firstOf(
          goalsRepository.watchWeek(key.childId, week),
          const <Goal>[],
        );
  final moods = await firstOf(
    ref.read(childMoodsProvider(key).future).asStream(),
    const <Mood>[],
  );
  final notes = notesRepository == null
      ? const <Note>[]
      : await firstOf(notesRepository.watchNotes(key.childId), const <Note>[]);

  return ReportExtras(
    avatar: child == null ? null : await childImageBytes(child),
    goals: goals,
    moods: moodsOfWeek(moods, week),
    therapistNotes: [
      for (final note in notes)
        if (note.byTherapist && inWeek(note.date)) note,
    ],
    trend: [
      for (final monday in lastFourWeeks(week))
        WeekStats.fromProgress(all, monday),
    ],
    counting: child?.counting,
  );
}

/// L'avatar choisi, sinon la photo de profil, sinon `null`.
///
/// Les avatars des assets sont en WebP : ils sont convertis en PNG, que le
/// PDF sait toujours afficher.
Future<Uint8List?> childImageBytes(Child child) async {
  try {
    if (isAvatar(child.avatar)) {
      final data = await rootBundle.load(avatarAsset(child.avatar));
      return webpToPng(data.buffer.asUint8List());
    }
    if (child.photo.startsWith('data:')) {
      return base64Decode(child.photo.substring(child.photo.indexOf(',') + 1));
    }
  } catch (error) {
    debugPrint('Image de l’enfant pour le PDF : $error');
  }
  return null;
}

/// Une image WebP en PNG (les autres formats sont rendus tels quels).
Uint8List webpToPng(Uint8List bytes) {
  final webp = img.decodeWebP(bytes);
  return webp == null ? bytes : Uint8List.fromList(img.encodePng(webp));
}
