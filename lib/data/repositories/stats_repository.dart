import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../models/mood.dart';
import '../models/week_stats.dart';
import '../sync/sync_service.dart';
import 'mood_repository.dart';
import 'progress_repository.dart';

/// Un enfant et une période (pour les statistiques avancées).
typedef StatsKey = ({ChildKey child, StatsPeriod period});

/// Les semaines de la période, de la plus ancienne à la plus récente
/// (la dernière est la semaine en cours).
final periodStatsProvider =
    Provider.family<AsyncValue<List<WeekStats>>, StatsKey>((ref, key) {
      final mondays = key.period.mondays(weekStart(DateTime.now()));
      return ref
          .watch(childProgressProvider(key.child))
          .whenData(
            (all) => [
              for (final monday in mondays) WeekStats.fromProgress(all, monday),
            ],
          );
    });

/// Les humeurs d'un enfant précis (parent ou thérapeute), de la plus
/// récente à la plus ancienne.
final childMoodsProvider = StreamProvider.family<List<Mood>, ChildKey>((
  ref,
  key,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return MoodRepository(
    FirebaseFirestore.instance,
    key.parentId.isEmpty ? user.uid : key.parentId,
    ref.watch(syncServiceProvider),
  ).watchAll(key.childId);
});

/// L'humeur de chaque jour de la semaine qui commence le lundi [week]
/// (du lundi au dimanche ; `null` si l'enfant n'a pas répondu).
List<Mood?> moodsOfWeek(List<Mood> moods, DateTime week) {
  final byDate = {for (final mood in moods) mood.date: mood};
  return [
    for (var day = 0; day < 7; day++)
      byDate[Mood.dateKey(DateTime(week.year, week.month, week.day + day))],
  ];
}
