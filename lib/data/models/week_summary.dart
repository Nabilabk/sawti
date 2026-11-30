import '../repositories/progress_repository.dart';
import 'goal.dart';
import 'mood.dart';
import 'progress.dart';

/// Un chiffre du résumé et celui de la semaine d'avant (`null` : pas de
/// comparaison possible, par exemple les nombres maîtrisés la première
/// semaine).
class SummaryIndicator {
  const SummaryIndicator(this.value, [this.previous]);

  final int value;
  final int? previous;

  /// Écart avec la semaine d'avant (0 sans comparaison).
  int get delta => previous == null ? 0 : value - previous!;

  bool get comparable => previous != null;
}

/// Le résumé d'une semaine terminée (du lundi au dimanche), comparée à la
/// semaine d'avant. Calculé à partir des activités, des humeurs et des
/// objectifs déjà sur l'appareil : il marche hors ligne.
class WeekSummary {
  const WeekSummary({
    required this.week,
    required this.routines,
    required this.sentences,
    required this.games,
    required this.stars,
    required this.mastered,
    required this.goalsReached,
    required this.goalsTotal,
    required this.topMood,
  });

  /// Le lundi de la semaine résumée.
  final DateTime week;
  final SummaryIndicator routines;
  final SummaryIndicator sentences;
  final SummaryIndicator games;
  final SummaryIndicator stars;

  /// Nombres de « Compter » maîtrisés à la fin de la semaine.
  final SummaryIndicator mastered;
  final SummaryIndicator goalsReached;
  final int goalsTotal;

  /// L'humeur la plus fréquente (une valeur de [moodValues]), ou `null`
  /// sans humeur dans la semaine.
  final String? topMood;

  /// Rien de fait dans la semaine : la carte invite à revenir plus tard.
  bool get isEmpty =>
      routines.value == 0 &&
      sentences.value == 0 &&
      games.value == 0 &&
      stars.value == 0 &&
      topMood == null;

  /// La semaine résumée le [today] : la dernière semaine terminée (celle
  /// qui finit le dimanche d'avant). Change chaque lundi.
  static DateTime summarizedWeek(DateTime today) =>
      weekStart(today).subtract(const Duration(days: 7));

  /// Le résumé de la semaine qui commence le lundi [week].
  ///
  /// [goals] et [previousGoals] : les objectifs des deux semaines ;
  /// [mastered] et [previousMastered] : les nombres maîtrisés gardés à la
  /// fin de chaque semaine.
  factory WeekSummary.compute({
    required DateTime week,
    required List<Progress> progress,
    required List<Mood> moods,
    required List<Goal> goals,
    required List<Goal> previousGoals,
    required int mastered,
    int? previousMastered,
  }) {
    final previous = week.subtract(const Duration(days: 7));
    List<Progress> during(DateTime start) {
      final end = start.add(const Duration(days: 7));
      return [
        for (final p in progress)
          if (!p.date.isBefore(start) && p.date.isBefore(end)) p,
      ];
    }

    final now = during(week);
    final before = during(previous);
    SummaryIndicator count(bool Function(Progress) test) =>
        SummaryIndicator(now.where(test).length, before.where(test).length);

    return WeekSummary(
      week: week,
      routines: count((p) => p.isRoutine),
      sentences: count((p) => p.isSentence),
      games: count((p) => p.isGame),
      stars: SummaryIndicator(
        ProgressStats.sumStars(now),
        ProgressStats.sumStars(before),
      ),
      mastered: SummaryIndicator(mastered, previousMastered),
      goalsReached: SummaryIndicator(
        goals.where((g) => g.reached).length,
        previousGoals.where((g) => g.reached).length,
      ),
      goalsTotal: goals.length,
      topMood: mostFrequentMood(moods, week),
    );
  }

  /// L'humeur la plus fréquente de la semaine [week] ; à égalité, la plus
  /// récente l'emporte.
  static String? mostFrequentMood(List<Mood> moods, DateTime week) {
    final first = Mood.dateKey(week);
    final last = Mood.dateKey(week.add(const Duration(days: 6)));
    final counts = <String, int>{};
    final lastSeen = <String, String>{};
    for (final mood in moods) {
      if (mood.date.compareTo(first) < 0 || mood.date.compareTo(last) > 0) {
        continue;
      }
      counts[mood.mood] = (counts[mood.mood] ?? 0) + 1;
      final seen = lastSeen[mood.mood];
      if (seen == null || mood.date.compareTo(seen) > 0) {
        lastSeen[mood.mood] = mood.date;
      }
    }
    if (counts.isEmpty) return null;
    final ranked = counts.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        return byCount != 0 ? byCount : lastSeen[b]!.compareTo(lastSeen[a]!);
      });
    return ranked.first;
  }
}
