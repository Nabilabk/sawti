import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/monitoring.dart';
import '../../data/models/progress.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/progress_repository.dart';
import 'progress_labels.dart';
import 'progress_pdf.dart';

/// Écran « Progrès » : étoiles par jour sur 7 jours (graphique en barres),
/// indicateurs de la semaine, navigation semaine précédente / suivante et
/// les 10 dernières activités.
///
/// Sans [childKey], c'est l'enfant actif du parent ; le thérapeute passe
/// l'enfant qu'il consulte.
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

  bool get _isCurrentWeek => !_week.isBefore(weekStart(DateTime.now()));

  bool _exporting = false;

  /// « Exporter en PDF » : bilan de la semaine affichée, puis partage
  /// (WhatsApp, e-mail...).
  Future<void> _export(ChildKey key, String name) async {
    final all = ref.read(childProgressProvider(key)).value;
    if (all == null) return;
    final locale = context.locale.toString();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _exporting = true);
    try {
      final bytes = await buildProgressPdf(
        childName: name,
        all: all,
        week: _week,
        locale: locale,
      );
      await shareProgressPdf(bytes, name);
    } catch (error, stack) {
      Monitoring.reportError(error, stack, reason: 'Export PDF');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('progress.exportError'.tr())));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _moveWeek(int weeks) {
    setState(() {
      // DateTime(...) plutôt qu'add(7 jours) : reste juste au changement
      // d'heure.
      _week = DateTime(_week.year, _week.month, _week.day + 7 * weeks);
    });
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

    return Scaffold(
      appBar: AppBar(
        title: Text('progress.title'.tr(args: [name])),
        actions: [
          if (key != null)
            IconButton(
              tooltip: 'progress.exportPdf'.tr(),
              onPressed: _exporting ? null : () => _export(key, name),
              icon: _exporting
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: key == null
            ? Center(child: Text('progress.noChild'.tr()))
            : ref
                  .watch(childProgressProvider(key))
                  .when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'progress.loadError'.tr(),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    data: (all) => _ProgressView(
                      all: all,
                      week: _week,
                      onPrevious: () => _moveWeek(-1),
                      onNext: _isCurrentWeek ? null : () => _moveWeek(1),
                    ),
                  ),
      ),
    );
  }
}

class _ProgressView extends StatelessWidget {
  const _ProgressView({
    required this.all,
    required this.week,
    required this.onPrevious,
    required this.onNext,
  });

  final List<Progress> all;
  final DateTime week;
  final VoidCallback onPrevious;

  /// `null` sur la semaine en cours (pas de semaine future).
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final stats = ProgressStats.forWeek(all, week);
    final locale = context.locale.toString();
    final textTheme = Theme.of(context).textTheme;
    final lastDay = DateTime(week.year, week.month, week.day + 6);
    final average = stats.averageRoutineDuration;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'progress.previousWeek'.tr(),
              icon: const Icon(Icons.chevron_left),
              onPressed: onPrevious,
            ),
            Expanded(
              child: Text(
                'progress.weekRange'.tr(
                  args: [
                    DateFormat.MMMd(locale).format(week),
                    DateFormat.MMMd(locale).format(lastDay),
                  ],
                ),
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'progress.nextWeek'.tr(),
              icon: const Icon(Icons.chevron_right),
              onPressed: onNext,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.star_rounded,
              color: Colors.amber,
              size: 40,
            ),
            title: Text(
              'progress.totalStars'.tr(
                args: ['${ProgressStats.sumStars(all)}'],
              ),
              style: textTheme.titleLarge,
            ),
            subtitle: Text(
              'progress.weekStars'.tr(args: ['${stats.weekStars}']),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: Text(
                    'progress.starsPerDay'.tr(),
                    style: textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 200,
                  child: StarsBarChart(
                    starsPerDay: stats.starsPerDay,
                    week: week,
                    locale: locale,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.6,
          children: [
            _StatTile(
              icon: Icons.schedule,
              value: '${stats.routinesDone}',
              label: 'progress.routinesDone'.tr(),
            ),
            _StatTile(
              icon: Icons.extension,
              value: '${stats.gamesPlayed}',
              label: 'progress.gamesPlayed'.tr(),
            ),
            _StatTile(
              icon: Icons.timer_outlined,
              value: average == null ? '—' : durationLabel(average),
              label: 'progress.averageRoutineTime'.tr(),
            ),
            _StatTile(
              icon: Icons.star_outline_rounded,
              value: '${stats.weekStars}',
              label: 'progress.starsThisWeek'.tr(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Section(
          title: 'progress.bestScores'.tr(),
          children: stats.bestScoreByGame.isEmpty
              ? [_EmptyLine('progress.noGames'.tr())]
              : [
                  for (final entry in stats.bestScoreByGame.entries)
                    ListTile(
                      leading: const Icon(Icons.emoji_events_outlined),
                      title: Text(gameLabel(entry.key)),
                      trailing: Text(
                        'progress.scoreOutOf10'.tr(args: ['${entry.value}']),
                        style: textTheme.titleMedium,
                      ),
                    ),
                ],
        ),
        const SizedBox(height: 12),
        _Section(
          title: 'progress.lastActivities'.tr(),
          children: all.isEmpty
              ? [_EmptyLine('progress.noActivities'.tr())]
              : [
                  for (final activity in ProgressStats.latest(all))
                    _ActivityTile(activity: activity, locale: locale),
                ],
        ),
      ],
    );
  }
}

/// Graphique en barres : les étoiles de chaque jour, du lundi au dimanche.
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
    final colorScheme = Theme.of(context).colorScheme;
    final most = starsPerDay.fold(0, math.max);
    final maxY = math.max(3, most + 1).toDouble();
    final interval = maxY <= 10 ? 1.0 : (maxY / 5).ceilToDouble();
    final labelStyle = TextStyle(
      color: colorScheme.onSurfaceVariant,
      fontSize: 12,
    );

    return BarChart(
      BarChartData(
        maxY: maxY,
        barTouchData: BarTouchData(enabled: false),
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: interval,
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
              reservedSize: 28,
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
                    style: labelStyle,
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
                  color: Colors.amber,
                  width: 18,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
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
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(value, style: theme.textTheme.titleLarge),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Text(text, textAlign: TextAlign.center),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.activity, required this.locale});

  final Progress activity;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final details = [
      DateFormat.MMMEd(locale).add_Hm().format(activity.date),
      if (activity.isGame)
        'progress.scoreOutOf10'.tr(args: ['${activity.score}']),
    ].join(' · ');
    return ListTile(
      leading: Icon(activity.isGame ? Icons.extension : Icons.schedule),
      title: Text(activityLabel(activity)),
      subtitle: Text(details),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Icon(
              i < activity.stars ? Icons.star_rounded : Icons.star_border,
              color: Colors.amber,
              size: 20,
            ),
        ],
      ),
    );
  }
}
