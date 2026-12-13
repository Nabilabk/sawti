import '../../data/models/counting_profile.dart';
import '../../data/models/letters_profile.dart';
import '../../data/repositories/therapist_repository.dart';
import '../counting/counting_parent_screen.dart';

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/models/mood.dart';
import '../../data/models/visual_message.dart';
import '../../data/models/week_stats.dart';
import '../../data/repositories/badge_repository.dart';
import '../../data/repositories/message_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/stats_repository.dart';
import '../games/game_type.dart';
import '../parent/space/parent_space_widgets.dart';
import 'mood_looks.dart';
import 'progress_labels.dart';
import '../../core/widgets/skeleton.dart';

/// Une courbe du graphique : son nom, sa couleur, la forme de ses points et
/// la valeur lue dans une semaine (ou un jour).
class StatsSeries {
  const StatsSeries(this.labelKey, this.color, this.marker, this.perDay);

  final String labelKey;
  final Color color;

  /// `circle`, `square` ou `cross` : la forme distingue aussi les courbes
  /// (pas seulement la couleur).
  final String marker;
  final List<int> Function(WeekStats week) perDay;

  int total(WeekStats week) => perDay(week).fold(0, (a, b) => a + b);
}

/// Les trois courbes, dans l'ordre fixe de la palette (validée : bleu,
/// orange, vert d'eau).
final List<StatsSeries> statsSeries = [
  StatsSeries(
    'stats.series.stars',
    const Color(0xFF2A78D6),
    'circle',
    (w) => w.starsPerDay,
  ),
  StatsSeries(
    'stats.series.routines',
    const Color(0xFFEB6834),
    'square',
    (w) => w.routinesPerDay,
  ),
  StatsSeries(
    'stats.series.games',
    const Color(0xFF1BAF7A),
    'cross',
    (w) => w.gamesPerDay,
  ),
];

/// Statistiques avancées d'un enfant : courbes (étoiles, routines, parties)
/// sur 1 semaine, 4 semaines ou 3 mois, humeurs de la semaine, et pour
/// chaque jeu le taux de réussite par niveau et les émotions les mieux et
/// les moins bien reconnues.
class AdvancedStatsScreen extends ConsumerStatefulWidget {
  const AdvancedStatsScreen({
    super.key,
    required this.childKey,
    required this.childName,
  });

  final ChildKey childKey;
  final String childName;

  @override
  ConsumerState<AdvancedStatsScreen> createState() =>
      _AdvancedStatsScreenState();
}

class _AdvancedStatsScreenState extends ConsumerState<AdvancedStatsScreen> {
  StatsPeriod _period = StatsPeriod.month;

  @override
  Widget build(BuildContext context) {
    final weeks = ref.watch(
      periodStatsProvider((child: widget.childKey, period: _period)),
    );
    final moods = ref.watch(childMoodsProvider(widget.childKey)).value ?? [];
    final currentWeek = weekStart(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: Text('stats.title'.tr(args: [widget.childName]))),
      body: ParentPage(
        children: [
          SegmentedButton<StatsPeriod>(
            showSelectedIcon: false,
            segments: [
              for (final period in StatsPeriod.values)
                ButtonSegment(
                  value: period,
                  label: Text('stats.period.${period.name}'.tr()),
                ),
            ],
            selected: {_period},
            onSelectionChanged: (selection) =>
                setState(() => _period = selection.first),
          ),
          const SizedBox(height: 16),
          ...weeks.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(32),
                child: SkeletonList(),
              ),
            ],
            error: (_, _) => [
              Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'progress.loadError'.tr(),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            data: (list) => [
              _TrendCard(weeks: list, period: _period),
              const SizedBox(height: 12),
              MoodWeekCard(
                moods: moodsOfWeek(moods, currentWeek),
                week: currentWeek,
              ),
              const SizedBox(height: 12),
              ExtrasCard(childKey: widget.childKey, period: _period),
              const SizedBox(height: 12),
              ..._gameCards(context, PeriodTotals(list)),
              const SizedBox(height: 12),
              SectionHeader(title: 'stats.countingTitle'.tr()),
              const SizedBox(height: 10),
              CountingProgressCard(
                profile:
                    ref
                        .watch(childDocProvider(widget.childKey))
                        .value
                        ?.counting ??
                    const CountingProfile(),
              ),
              const SizedBox(height: 12),
              SectionHeader(title: 'stats.lettersTitle'.tr()),
              const SizedBox(height: 10),
              LettersProgressCard(
                profile:
                    ref
                        .watch(childDocProvider(widget.childKey))
                        .value
                        ?.letters ??
                    const LettersProfile(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _gameCards(BuildContext context, PeriodTotals totals) {
    final games = [
      for (final game in GameType.values)
        if (totals.levels[game.id]?.values.any((s) => s.played > 0) ?? false)
          game,
    ];
    return [
      SectionHeader(title: 'stats.gamesTitle'.tr()),
      const SizedBox(height: 10),
      if (games.isEmpty)
        Text(
          'stats.noGames'.tr(),
          style: ParentTheme.body(14, color: ParentColors.textMuted),
        ),
      for (final game in games) ...[
        _GameCard(
          game: game,
          levels: totals.levels[game.id]!,
          emotions: game == GameType.emotions
              ? totals.emotionsByRate
              : const [],
        ),
        const SizedBox(height: 10),
      ],
    ];
  }
}

/// Les points du graphique : un par jour sur une semaine, un par semaine
/// sinon. Chaque point : son étiquette et ses valeurs (une par courbe).
List<({String label, List<int> values})> trendPoints(
  List<WeekStats> weeks,
  StatsPeriod period,
  String locale,
) {
  if (period == StatsPeriod.week && weeks.isNotEmpty) {
    final week = weeks.last;
    return [
      for (var day = 0; day < 7; day++)
        (
          label: DateFormat.E(locale).format(
            DateTime(week.week.year, week.week.month, week.week.day + day),
          ),
          values: [for (final s in statsSeries) s.perDay(week)[day]],
        ),
    ];
  }
  return [
    for (final week in weeks)
      (
        label: DateFormat.Md(locale).format(week.week),
        values: [for (final s in statsSeries) s.total(week)],
      ),
  ];
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.weeks, required this.period});

  final List<WeekStats> weeks;
  final StatsPeriod period;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final points = trendPoints(weeks, period, locale);
    final textTheme = Theme.of(context).textTheme;

    return ParentCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            period == StatsPeriod.week
                ? 'stats.trendByDay'.tr()
                : 'stats.trendByWeek'.tr(),
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          // Légende : forme + nom + total de la période (jamais la couleur
          // seule).
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              for (final (index, series) in statsSeries.indexed)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SeriesMarker(series: series),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '${series.labelKey.tr()} · '
                        '${points.fold(0, (sum, p) => sum + p.values[index])}',
                        style: ParentTheme.body(13, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: Directionality(
              // Le temps va de gauche à droite, même en arabe.
              textDirection: ui.TextDirection.ltr,
              child: TrendLineChart(points: points),
            ),
          ),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text('stats.showTable'.tr(), style: textTheme.bodyMedium),
              children: [_TrendTable(points: points)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Le petit symbole d'une courbe (même forme que ses points).
class SeriesMarker extends StatelessWidget {
  const SeriesMarker({super.key, required this.series, this.size = 10});

  final StatsSeries series;
  final double size;

  @override
  Widget build(BuildContext context) {
    return switch (series.marker) {
      'square' => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: series.color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      'cross' => Icon(Icons.close_rounded, size: size + 4, color: series.color),
      _ => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: series.color, shape: BoxShape.circle),
      ),
    };
  }
}

/// Le graphique en courbes (fl_chart) : un seul axe (des nombres), lignes
/// de 2 px, points de 8 px, info-bulle au toucher.
class TrendLineChart extends StatelessWidget {
  const TrendLineChart({super.key, required this.points});

  final List<({String label, List<int> values})> points;

  @override
  Widget build(BuildContext context) {
    final most = points.fold(
      0,
      (m, p) => math.max(m, p.values.fold(0, math.max)),
    );
    final interval = most <= 4
        ? 1.0
        : most <= 10
        ? 2.0
        : most <= 25
        ? 5.0
        : (most / 4 / 10).ceil() * 10.0;
    final maxY = math.max(3.0, ((most + 1) / interval).ceil() * interval);
    final labelStyle = ParentTheme.body(11.5, color: ParentColors.textMuted);
    // 13 semaines : une étiquette sur deux pour qu'elles ne se touchent pas.
    final labelEvery = points.length > 8 ? 2 : 1;

    FlDotPainter painter(StatsSeries series) => switch (series.marker) {
      'square' => FlDotSquarePainter(
        size: 8,
        color: series.color,
        strokeWidth: 2,
        strokeColor: Colors.white,
      ),
      'cross' => FlDotCrossPainter(size: 10, width: 2.5, color: series.color),
      _ => FlDotCirclePainter(
        radius: 4,
        color: series.color,
        strokeWidth: 2,
        strokeColor: Colors.white,
      ),
    };

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY,
        minX: 0,
        maxX: math.max(1, points.length - 1).toDouble(),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: interval,
          getDrawingHorizontalLine: (_) =>
              const FlLine(color: ParentColors.divider, strokeWidth: 1),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: interval,
              getTitlesWidget: (value, meta) =>
                  Text('${value.toInt()}', style: labelStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final index = value.round();
                if (index < 0 ||
                    index >= points.length ||
                    value != index.toDouble() ||
                    (points.length - 1 - index) % labelEvery != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(points[index].label, style: labelStyle),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => Colors.white,
            tooltipBorder: const BorderSide(color: ParentColors.border),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (spots) => [
              for (final spot in spots)
                LineTooltipItem(
                  '${spot.barIndex == 0 ? '${points[spot.x.toInt()].label}\n' : ''}'
                  '${statsSeries[spot.barIndex].labelKey.tr()} : ${spot.y.toInt()}',
                  ParentTheme.body(12.5, weight: FontWeight.w600),
                ),
            ],
          ),
        ),
        lineBarsData: [
          for (final (index, series) in statsSeries.indexed)
            LineChartBarData(
              spots: [
                for (final (x, point) in points.indexed)
                  FlSpot(x.toDouble(), point.values[index].toDouble()),
              ],
              color: series.color,
              barWidth: 2,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) => painter(series),
              ),
            ),
        ],
      ),
    );
  }
}

/// Les chiffres du graphique en tableau (lecture sans couleur).
class _TrendTable extends StatelessWidget {
  const _TrendTable({required this.points});

  final List<({String label, List<int> values})> points;

  @override
  Widget build(BuildContext context) {
    final header = ParentTheme.body(12.5, weight: FontWeight.w600);
    final cell = ParentTheme.body(12.5);
    Widget pad(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: child,
    );
    return Table(
      border: const TableBorder(
        horizontalInside: BorderSide(color: ParentColors.divider),
      ),
      children: [
        TableRow(
          children: [
            pad(Text('stats.period.label'.tr(), style: header)),
            for (final series in statsSeries)
              pad(Text(series.labelKey.tr(), style: header)),
          ],
        ),
        for (final point in points)
          TableRow(
            children: [
              pad(Text(point.label, style: cell)),
              for (final value in point.values)
                pad(Text('$value', style: cell)),
            ],
          ),
      ],
    );
  }
}

/// Les humeurs de la semaine : une pastille par jour avec le visage de
/// l'humeur choisie (vide si l'enfant n'a pas répondu).
class MoodWeekCard extends StatelessWidget {
  const MoodWeekCard({super.key, required this.moods, required this.week});

  final List<Mood?> moods;
  final DateTime week;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'stats.moodsTitle'.tr(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var day = 0; day < 7; day++)
                Expanded(
                  child: _MoodDot(
                    mood: moods[day],
                    dayLabel: DateFormat.E(
                      locale,
                    ).format(DateTime(week.year, week.month, week.day + day)),
                  ),
                ),
            ],
          ),
          if (moods.every((m) => m == null)) ...[
            const SizedBox(height: 8),
            Text(
              'stats.noMoods'.tr(),
              style: ParentTheme.body(13, color: ParentColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Messages en images, badges gagnés et cartes imprimées pendant la
/// période. Un tiret tant qu'un chiffre n'est pas connu (hors ligne) :
/// jamais un faux zéro.
class ExtrasCard extends ConsumerWidget {
  const ExtrasCard({super.key, required this.childKey, required this.period});

  final ChildKey childKey;
  final StatsPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final from = period.mondays(weekStart(DateTime.now())).first;
    // Les dates à venir n'existent pas : la fin est large.
    final to = DateTime.now().add(const Duration(days: 1));
    final messages = ref.watch(childMessagesProvider(childKey)).value;
    final badges = ref.watch(badgesOfChildProvider(childKey)).value;
    final cards = ref.watch(
      printedCardsProvider((child: childKey, period: period)),
    );
    final count = messages == null
        ? null
        : MessageCount.between(
            messages,
            from,
            to,
            limit: VisualMessage.historyLimit,
          );
    final earned = badges?.where((b) => !b.earnedAt.isBefore(from)).length;
    final printed = cards?.values.fold(0, (a, b) => a + b);

    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'stats.extrasTitle'.tr(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final (icon, label, value) in [
            (Icons.sms_outlined, 'stats.messages', count?.label),
            (
              Icons.reply_rounded,
              'stats.replies',
              count == null ? null : '${count.replied}',
            ),
            (
              Icons.workspace_premium_outlined,
              'stats.badges',
              earned == null ? null : '$earned',
            ),
            (
              Icons.print_outlined,
              'stats.cards',
              printed == null ? null : '$printed',
            ),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: MergeSemantics(
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: ParentColors.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(label.tr(), style: ParentTheme.body(14)),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      value ?? '–',
                      style: ParentTheme.body(16, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MoodDot extends StatelessWidget {
  const _MoodDot({required this.mood, required this.dayLabel});

  final Mood? mood;
  final String dayLabel;

  @override
  Widget build(BuildContext context) {
    final look = mood == null ? null : moodLooks[mood!.mood];
    final name = mood == null
        ? 'stats.noMood'.tr()
        : 'calm.mood_${mood!.mood}'.tr();
    return Tooltip(
      message: '$dayLabel · $name',
      child: Semantics(
        label: '$dayLabel : $name',
        excludeSemantics: true,
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: look == null
                    ? ParentColors.divider
                    : look.color.withValues(alpha: 0.18),
                border: Border.all(
                  color: look?.color ?? ParentColors.border,
                  width: 2,
                ),
              ),
              child: look == null ? null : PictogramImage(look.image),
            ),
            const SizedBox(height: 4),
            Text(
              dayLabel,
              style: ParentTheme.body(11.5, color: ParentColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un jeu : taux de réussite par niveau, et pour le jeu des émotions les
/// émotions les mieux et les moins bien reconnues.
class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.game,
    required this.levels,
    required this.emotions,
  });

  final GameType game;
  final Map<int, LevelStats> levels;
  final List<MapEntry<String, EmotionStats>> emotions;

  @override
  Widget build(BuildContext context) {
    final best = emotions.take(2).toList();
    final worst = emotions.reversed
        .where((e) => !best.contains(e))
        .take(2)
        .toList();
    String emotionText(MapEntry<String, EmotionStats> e) =>
        '${'games.emotions.names.${e.key}'.tr()} (${(e.value.rate * 100).round()} %)';

    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: game.icon, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  gameLabel(game.id),
                  style: ParentTheme.body(16, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final level in [1, 2, 3])
            if ((levels[level]?.played ?? 0) > 0) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'stats.level'.tr(args: ['$level']),
                      style: ParentTheme.body(14),
                    ),
                  ),
                  Text(
                    'stats.successRate'.tr(
                      args: [
                        '${(levels[level]!.rate * 100).round()}',
                        '${levels[level]!.played}',
                      ],
                    ),
                    style: ParentTheme.body(13.5, weight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: levels[level]!.rate,
                  minHeight: 8,
                  color: ParentColors.accent,
                  backgroundColor: ParentColors.divider,
                ),
              ),
              const SizedBox(height: 12),
            ],
          if (best.isNotEmpty) ...[
            const Divider(),
            const SizedBox(height: 4),
            _EmotionLine(
              icon: Icons.thumb_up_alt_outlined,
              label: 'stats.bestEmotions'.tr(),
              value: best.map(emotionText).join(', '),
            ),
            if (worst.isNotEmpty) ...[
              const SizedBox(height: 8),
              _EmotionLine(
                icon: Icons.school_outlined,
                label: 'stats.worstEmotions'.tr(),
                value: worst.map(emotionText).join(', '),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _EmotionLine extends StatelessWidget {
  const _EmotionLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: ParentColors.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label\n',
                  style: ParentTheme.body(12.5, color: ParentColors.textMuted),
                ),
                TextSpan(
                  text: value,
                  style: ParentTheme.body(14, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Ouvre les statistiques avancées de l'enfant [key].
Future<void> openAdvancedStats(
  BuildContext context,
  ChildKey key,
  String childName,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ParentSpace(
        child: AdvancedStatsScreen(childKey: key, childName: childName),
      ),
    ),
  );
}
