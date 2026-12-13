import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/models/progress.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import '../parent/space/parent_space_widgets.dart';
import 'activity_history_screen.dart';
import 'activity_tile.dart';
import 'advanced_stats_screen.dart' deferred as stats;
import 'progress_labels.dart';
import 'progress_pdf.dart' deferred as pdf_report;
import 'report_extras.dart';
import '../../core/widgets/skeleton.dart';

/// Écran « Progrès » : étoiles par jour sur 7 jours (graphique en barres),
/// comparaison avec la semaine précédente, indicateurs, meilleur score par
/// jeu et les 10 dernières activités. Bouton « Exporter PDF ».
///
/// Sans [childKey], c'est l'onglet de l'enfant actif du parent. Le
/// thérapeute l'ouvre comme une page, avec [childKey] et un bouton retour.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key, this.childKey, this.childName});

  final ChildKey? childKey;
  final String? childName;

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  /// Le lundi de la semaine affichée.
  DateTime _week = weekStart(DateTime.now());

  bool _exporting = false;

  bool get _isCurrentWeek => !_week.isBefore(weekStart(DateTime.now()));

  void _moveWeek(int weeks) {
    setState(() {
      // DateTime(...) plutôt qu'add(7 jours) : reste juste au changement
      // d'heure.
      _week = DateTime(_week.year, _week.month, _week.day + 7 * weeks);
    });
  }

  Future<void> _export(ChildKey key, String name) async {
    final all = ref.read(childProgressProvider(key)).value;
    if (all == null) return;
    setState(() => _exporting = true);
    // L'enfant (pour l'avatar) : l'enfant actif du parent, ou un enfant
    // suivi par le thérapeute.
    final selected = ref.read(selectedChildProvider);
    final followed = ref.read(therapistChildrenProvider).value ?? const [];
    final child = selected?.id == key.childId
        ? selected
        : followed.where((c) => c.id == key.childId).firstOrNull;
    final week = _week;
    await pdf_report.loadLibrary();
    if (!mounted) return;
    await pdf_report.exportWeekPdf(
      context,
      childName: name,
      all: all,
      week: week,
      loadExtras: () =>
          loadReportExtras(ref, key: key, week: week, all: all, child: child),
    );
    if (mounted) setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(selectedChildProvider);
    final key =
        widget.childKey ??
        (selected == null
            ? null
            : (parentId: selected.parentId, childId: selected.id));
    final name = widget.childName ?? selected?.firstName ?? '';
    final asPage = widget.childKey != null;

    final exportButton = key == null
        ? null
        : OutlinedButton.icon(
            onPressed: _exporting ? null : () => _export(key, name),
            icon: _exporting
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: Text('progress.exportPdf'.tr()),
          );

    return Scaffold(
      appBar: asPage
          ? AppBar(title: Text('progress.title'.tr(args: [name])))
          : null,
      body: ParentPage(
        children: [
          PageHeader(
            title: 'space.nav.progress'.tr(),
            subtitle: asPage ? null : name,
            action: exportButton,
          ),
          const SizedBox(height: 16),
          if (key != null) ...[
            ParentCard(
              onTap: () async {
                await stats.loadLibrary();
                if (context.mounted) {
                  await stats.openAdvancedStats(context, key, name);
                }
              },
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const IconBadge(icon: Icons.show_chart, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'stats.open'.tr(),
                          style: ParentTheme.body(15, weight: FontWeight.w600),
                        ),
                        Text(
                          'stats.openHint'.tr(),
                          style: ParentTheme.body(
                            13,
                            color: ParentColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (key == null)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text('progress.noChild'.tr(), textAlign: TextAlign.center),
            )
          else
            ...ref
                .watch(childProgressProvider(key))
                .when(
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
                  data: (all) => _content(context, all, key, name),
                ),
        ],
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    List<Progress> all,
    ChildKey key,
    String name,
  ) {
    final stats = ProgressStats.forWeek(all, _week);
    final previous = ProgressStats.forWeek(
      all,
      DateTime(_week.year, _week.month, _week.day - 7),
    );
    final delta = stats.weekStars - previous.weekStars;
    final locale = context.locale.toString();
    final lastDay = DateTime(_week.year, _week.month, _week.day + 6);
    final average = stats.averageRoutineDuration;

    return [
      // Semaine précédente / suivante.
      ParentCard(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            IconButton(
              tooltip: 'progress.previousWeek'.tr(),
              icon: const Icon(Icons.chevron_left),
              onPressed: () => _moveWeek(-1),
            ),
            Expanded(
              child: Text(
                'progress.weekRange'.tr(
                  args: [
                    DateFormat.MMMd(locale).format(_week),
                    DateFormat.MMMd(locale).format(lastDay),
                  ],
                ),
                textAlign: TextAlign.center,
                style: ParentTheme.body(15, weight: FontWeight.w600),
              ),
            ),
            IconButton(
              tooltip: 'progress.nextWeek'.tr(),
              icon: const Icon(Icons.chevron_right),
              onPressed: _isCurrentWeek ? null : () => _moveWeek(1),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      // Étoiles de la semaine et graphique.
      ParentCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'progress.starsThisWeek'.tr(),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            // Wrap : la comparaison passe à la ligne si le texte est grand.
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${stats.weekStars}', style: ParentTheme.display(34)),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.star_rounded,
                      color: ParentColors.star,
                      size: 30,
                    ),
                  ],
                ),
                if (previous.weekStars > 0 || stats.weekStars > 0)
                  delta >= 0
                      ? ParentChip(
                          icon: Icons.arrow_upward,
                          label: 'space.progress.vsLastWeek'.tr(
                            args: ['+$delta'],
                          ),
                          background: ParentColors.greenSoft,
                          foreground: ParentColors.green,
                        )
                      : ParentChip(
                          icon: Icons.arrow_downward,
                          label: 'space.progress.vsLastWeek'.tr(
                            args: ['$delta'],
                          ),
                          background: ParentColors.pictoBackground,
                          foreground: ParentColors.textMuted,
                        ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 170,
              child: StarsBarChart(
                starsPerDay: stats.starsPerDay,
                week: _week,
                locale: locale,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      GridView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: 136,
        ),
        children: [
          _StatTile(
            icon: Icons.schedule,
            background: ParentColors.amberSoft,
            foreground: ParentColors.amber,
            value: '${stats.routinesDone}',
            label: 'progress.routinesDone'.tr(),
          ),
          _StatTile(
            icon: Icons.extension_outlined,
            value: '${stats.gamesPlayed}',
            label: 'progress.gamesPlayed'.tr(),
          ),
          _StatTile(
            icon: Icons.timer_outlined,
            background: ParentColors.greenSoft,
            foreground: ParentColors.green,
            value: average == null ? '—' : durationLabel(average),
            label: 'progress.averageRoutineTime'.tr(),
          ),
          _StatTile(
            icon: Icons.star_rounded,
            background: ParentColors.amberSoft,
            foreground: ParentColors.amber,
            value: '${ProgressStats.sumStars(all)}',
            label: 'space.progress.totalStars'.tr(),
          ),
        ],
      ),
      const SizedBox(height: 12),
      ParentCard(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'progress.bestScores'.tr(),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (stats.bestScoreByGame.isEmpty)
              Text(
                'progress.noGames'.tr(),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            for (final entry in stats.bestScoreByGame.entries) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      gameLabel(entry.key),
                      style: ParentTheme.body(14),
                    ),
                  ),
                  Text(
                    'progress.scoreOutOf10'.tr(args: ['${entry.value}']),
                    style: ParentTheme.body(14, weight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (entry.value / 10).clamp(0.0, 1.0),
                  minHeight: 8,
                  color: ParentColors.accent,
                  backgroundColor: ParentColors.divider,
                ),
              ),
              const SizedBox(height: 14),
            ],
          ],
        ),
      ),
      const SizedBox(height: 24),
      SectionHeader(
        title: 'progress.lastActivities'.tr(),
        action: all.isEmpty ? null : 'space.seeAll'.tr(),
        onAction: () => openActivityHistory(context, key, name),
      ),
      const SizedBox(height: 10),
      ActivityList(
        activities: ProgressStats.latest(all),
        emptyText: 'progress.noActivities'.tr(),
      ),
    ];
  }
}

/// Graphique en barres : les étoiles de chaque jour, du lundi au dimanche.
/// La barre d'aujourd'hui est en bleu, les autres en bleu pâle.
class StarsBarChart extends StatelessWidget {
  const StarsBarChart({
    super.key,
    required this.starsPerDay,
    required this.week,
    required this.locale,
  });

  final List<int> starsPerDay;
  final DateTime week;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final most = starsPerDay.fold(0, math.max);
    // Pas de 1, 2, 5, 10... et un maximum qui tombe sur un pas, pour que
    // l'échelle reste régulière.
    final interval = most <= 4
        ? 1.0
        : most <= 8
        ? 2.0
        : most <= 20
        ? 5.0
        : (most / 4 / 10).ceil() * 10.0;
    final maxY = math.max(3.0, ((most + 1) / interval).ceil() * interval);
    final now = DateTime.now();
    final todayIndex = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(week).inDays;
    final labelStyle = ParentTheme.body(12, color: ParentColors.textMuted);

    return BarChart(
      BarChartData(
        maxY: maxY,
        barTouchData: BarTouchData(enabled: false),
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
              reservedSize: 24,
              interval: interval,
              getTitlesWidget: (value, meta) =>
                  Text('${value.toInt()}', style: labelStyle),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              getTitlesWidget: (value, meta) {
                final day = DateTime(
                  week.year,
                  week.month,
                  week.day + value.toInt(),
                );
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    DateFormat.E(locale).format(day),
                    style: value.toInt() == todayIndex
                        ? labelStyle.copyWith(
                            fontWeight: FontWeight.w700,
                            color: ParentColors.text,
                          )
                        : labelStyle,
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < 7; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: starsPerDay[i].toDouble(),
                  color: i == todayIndex
                      ? ParentColors.accent
                      : ParentColors.barMuted,
                  width: 20,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                    bottom: Radius.circular(3),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    this.background = ParentColors.accentSoft,
    this.foreground = ParentColors.ink,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconBadge(
            icon: icon,
            size: 32,
            background: background,
            foreground: foreground,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: ParentTheme.display(22)),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ParentTheme.body(
              13,
              color: ParentColors.textMuted,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}
