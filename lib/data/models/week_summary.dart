import '../repositories/progress_repository.dart';
import 'badge.dart';
import 'goal.dart';
import 'mood.dart';
import 'progress.dart';
import 'visual_message.dart';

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
    this.messages = const SummaryIndicator(0),
    this.messageCount = const MessageCount(),
    this.badges = const SummaryIndicator(0),
    this.badgeIds = const [],
    this.cards = const SummaryIndicator(0),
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

  /// Messages en images envoyés à l'enfant, et le détail de la semaine
  /// (réponses, compte complet ou non).
  final SummaryIndicator messages;
  final MessageCount messageCount;

  /// Badges de « Mon album » gagnés, et leurs ids du premier au dernier.
  final SummaryIndicator badges;
  final List<String> badgeIds;

  /// Cartes imprimées par le parent.
  final SummaryIndicator cards;

  /// Rien de fait dans la semaine : la carte invite à revenir plus tard.
  bool get isEmpty =>
      routines.value == 0 &&
      sentences.value == 0 &&
      games.value == 0 &&
      stars.value == 0 &&
      messages.value == 0 &&
      badges.value == 0 &&
      cards.value == 0 &&
      topMood == null;

  /// La semaine résumée le [today] : la dernière semaine terminée (celle
  /// qui finit le dimanche d'avant). Change chaque lundi.
  static DateTime summarizedWeek(DateTime today) =>
      _addDays(weekStart(today), -7);

  /// Au jour près, même quand l'heure change pendant la semaine (une durée
  /// de 7 x 24 h tomberait alors à 23 h la veille).
  static DateTime _addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  /// Le lundi d'avant [week].
  static DateTime previousWeek(DateTime week) => _addDays(week, -7);

  /// Le résumé de la semaine qui commence le lundi [week].
  ///
  /// [goals] et [previousGoals] : les objectifs des deux semaines ;
  /// [mastered] et [previousMastered] : les nombres maîtrisés gardés à la
  /// fin de chaque semaine ; [messages] : du plus récent au plus ancien,
  /// [messageLimit] au plus ; [cards] et [previousCards] : les cartes
  /// imprimées pendant chaque semaine.
  factory WeekSummary.compute({
    required DateTime week,
    required List<Progress> progress,
    required List<Mood> moods,
    required List<Goal> goals,
    required List<Goal> previousGoals,
    required int mastered,
    int? previousMastered,
    List<VisualMessage> messages = const [],
    int messageLimit = VisualMessage.historyLimit,
    List<ChildBadge> badges = const [],
    int cards = 0,
    int previousCards = 0,
  }) {
    final previous = previousWeek(week);
    List<Progress> during(DateTime start) {
      final end = _addDays(start, 7);
      return [
        for (final p in progress)
          if (!p.date.isBefore(start) && p.date.isBefore(end)) p,
      ];
    }

    final now = during(week);
    final before = during(previous);
    SummaryIndicator count(bool Function(Progress) test) =>
        SummaryIndicator(now.where(test).length, before.where(test).length);

    MessageCount sentDuring(DateTime start) => MessageCount.between(
      messages,
      start,
      _addDays(start, 7),
      limit: messageLimit,
    );
    final sent = sentDuring(week);
    final sentBefore = sentDuring(previous);
    List<ChildBadge> earnedDuring(DateTime start) => [
      for (final badge in badges)
        if (!badge.earnedAt.isBefore(start) &&
            badge.earnedAt.isBefore(_addDays(start, 7)))
          badge,
    ]..sort((a, b) => a.earnedAt.compareTo(b.earnedAt));
    final earned = earnedDuring(week);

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
      // Un compte coupé ne se compare pas.
      messages: SummaryIndicator(
        sent.sent,
        sentBefore.complete ? sentBefore.sent : null,
      ),
      messageCount: sent,
      badges: SummaryIndicator(earned.length, earnedDuring(previous).length),
      badgeIds: [for (final badge in earned) badge.id],
      cards: SummaryIndicator(cards, previousCards),
    );
  }

  /// L'humeur la plus fréquente de la semaine [week] ; à égalité, la plus
  /// récente l'emporte.
  static String? mostFrequentMood(List<Mood> moods, DateTime week) {
    final first = Mood.dateKey(week);
    final last = Mood.dateKey(_addDays(week, 6));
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
