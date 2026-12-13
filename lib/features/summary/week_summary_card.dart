import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/models/child.dart';
import '../../data/models/goal.dart';
import '../../data/models/mood.dart';
import '../../data/models/week_summary.dart';
import '../../data/models/week_stats.dart';
import '../../data/repositories/badge_repository.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/goals_repository.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/mood_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/stats_repository.dart';
import '../../data/seed/badges.dart';
import '../settings/settings_provider.dart';

/// Les nombres maîtrisés à la fin de chaque semaine, gardés sur l'appareil
/// (le profil « Compter » ne garde que l'état du moment).
String _masteredKey(String childId, DateTime week) =>
    'weekSummary.mastered.$childId.${Mood.dateKey(week)}';

/// Le résumé de la dernière semaine terminée de l'enfant actif, ou `null`
/// sans enfant ou avant que ses activités soient chargées.
final weekSummaryProvider = Provider<WeekSummary?>((ref) {
  final child = ref.watch(selectedChildProvider);
  final progress = ref.watch(progressProvider).value;
  if (child == null || progress == null) return null;
  final moods = ref.watch(moodsProvider).value ?? const <Mood>[];
  final week = WeekSummary.summarizedWeek(DateTime.now());
  final previous = WeekSummary.previousWeek(week);
  final ChildKey key = (parentId: child.parentId, childId: child.id);
  List<Goal> goalsOf(DateTime w) =>
      ref.watch(weekGoalsProvider((child: key, week: w))).value ??
      const <Goal>[];

  // Nombres maîtrisés : gardés la première fois que le résumé de cette
  // semaine est calculé, pour la comparaison de la semaine suivante.
  final prefs = ref.watch(sharedPreferencesProvider);
  final masteredNow = child.counting.mastered.length;
  final stored = prefs.getInt(_masteredKey(child.id, week));
  if (stored == null) {
    prefs.setInt(_masteredKey(child.id, week), masteredNow);
  }

  final cards =
      ref.watch(
        printedCardsProvider((child: key, period: StatsPeriod.month)),
      ) ??
      const <DateTime, int>{};

  return WeekSummary.compute(
    week: week,
    progress: progress,
    moods: moods,
    goals: goalsOf(week),
    previousGoals: goalsOf(previous),
    mastered: stored ?? masteredNow,
    previousMastered: prefs.getInt(_masteredKey(child.id, previous)),
    messages: ref.watch(childMessagesProvider(key)).value ?? const [],
    badges: ref.watch(childBadgesProvider).value ?? const [],
    cards: cards[week] ?? 0,
    previousCards: cards[previous] ?? 0,
  );
});

/// Carte « Résumé de la semaine » en haut de l'espace parent : deux
/// phrases, puis chaque chiffre avec une flèche par rapport à la semaine
/// d'avant.
class WeekSummaryCard extends ConsumerWidget {
  const WeekSummaryCard({super.key, required this.child});

  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(weekSummaryProvider);
    if (summary == null) return const SizedBox.shrink();
    final locale = context.locale.toString();
    final days = DateFormat.MMMd(locale);
    final range = 'summary.range'.tr(
      args: [
        days.format(summary.week),
        days.format(summary.week.add(const Duration(days: 6))),
      ],
    );
    final muted = ParentTheme.body(14, color: ParentColors.textMuted);

    return ParentCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBadge(icon: Icons.insights_rounded, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'summary.title'.tr(),
                      style: ParentTheme.body(17, weight: FontWeight.w700),
                    ),
                    Text(range, style: muted),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (summary.isEmpty)
            Text('summary.empty'.tr(args: [child.firstName]), style: muted)
          else ...[
            for (final sentence in summarySentences(
              summary,
              child.firstName,
              context.locale.languageCode,
            ))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(sentence, style: ParentTheme.body(15)),
              ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 520 ? 3 : 2;
                const gap = 8.0;
                final width =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final (label, indicator, text) in [
                      ('summary.routines', summary.routines, null),
                      ('summary.sentences', summary.sentences, null),
                      ('summary.games', summary.games, null),
                      ('summary.mastered', summary.mastered, null),
                      ('summary.stars', summary.stars, null),
                      (
                        'summary.goals',
                        summary.goalsReached,
                        summary.goalsTotal == 0
                            ? 'summary.no_goals'.tr()
                            : '${summary.goalsReached.value}/${summary.goalsTotal}',
                      ),
                      // Montrés seulement quand ils servent : tous les
                      // parents n'envoient pas de messages chaque semaine.
                      if (_used(summary.messages))
                        (
                          'summary.messages',
                          summary.messages,
                          summary.messageCount.label,
                        ),
                      if (_used(summary.badges))
                        ('summary.badges', summary.badges, null),
                      if (_used(summary.cards))
                        ('summary.cards', summary.cards, null),
                    ])
                      SizedBox(
                        width: width,
                        child: _IndicatorTile(
                          label: label.tr(),
                          indicator: indicator,
                          text: text,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.emoji_emotions_outlined,
                  size: 20,
                  color: ParentColors.textMuted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    summary.topMood == null
                        ? 'summary.no_mood'.tr()
                        : 'summary.top_mood'.tr(
                            args: ['calm.mood_${summary.topMood}'.tr()],
                          ),
                    style: muted,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Quelque chose cette semaine-là ou la semaine d'avant.
bool _used(SummaryIndicator indicator) =>
    indicator.value > 0 || (indicator.previous ?? 0) > 0;

/// Les phrases du résumé, dans la langue de l'app (« La semaine dernière,
/// Mango a terminé 12 routines, 3 de plus que la semaine d'avant. »).
List<String> summarySentences(
  WeekSummary summary,
  String name,
  String language,
) {
  final badgeNames = [
    for (final id in summary.badgeIds)
      if (badgeById(id) case final badge?) badge.name(language),
  ];
  return [
    'summary.sentence.routines'.tr(
      namedArgs: {
        'name': name,
        'count': '${summary.routines.value}',
        'diff': _diffText(summary.routines),
      },
    ),
    'summary.sentence.activities'.tr(
      namedArgs: {
        'name': name,
        'sentences': '${summary.sentences.value}',
        'games': '${summary.games.value}',
      },
    ),
    if (summary.messages.value > 0)
      'summary.sentence.messages'.tr(
        namedArgs: {
          'name': name,
          'messages': summary.messageCount.label,
          'replies': '${summary.messageCount.replied}',
        },
      ),
    if (badgeNames.isNotEmpty)
      'summary.sentence.badges'.tr(
        args: [badgeNames.join(language == 'ar' ? '، ' : ', ')],
      ),
  ];
}

String _diffText(SummaryIndicator indicator) {
  final delta = indicator.delta;
  if (delta > 0) return 'summary.diff.more'.tr(args: ['$delta']);
  if (delta < 0) return 'summary.diff.less'.tr(args: ['${-delta}']);
  return 'summary.diff.same'.tr();
}

class _IndicatorTile extends StatelessWidget {
  const _IndicatorTile({
    required this.label,
    required this.indicator,
    this.text,
  });

  final String label;
  final SummaryIndicator indicator;

  /// Remplace le chiffre (par exemple `2/3` pour les objectifs).
  final String? text;

  @override
  Widget build(BuildContext context) {
    final delta = indicator.delta;
    final (icon, color) = !indicator.comparable
        ? (null, ParentColors.textMuted)
        : delta > 0
        ? (Icons.arrow_upward_rounded, ParentColors.green)
        : delta < 0
        ? (Icons.arrow_downward_rounded, ParentColors.amber)
        : (Icons.remove_rounded, ParentColors.textMuted);

    return Semantics(
      container: true,
      label:
          '$label : ${text ?? indicator.value}'
          '${indicator.comparable ? ', ${_diffText(indicator)}' : ''}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            color: ParentColors.pictoBackground,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      text ?? '${indicator.value}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.display(22),
                    ),
                  ),
                  const Spacer(),
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: color),
                    if (delta != 0)
                      Text(
                        '${delta.abs()}',
                        style: ParentTheme.body(
                          13,
                          weight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ParentTheme.body(12.5, color: ParentColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
