import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../app/parent_theme.dart';
import '../../data/models/progress.dart';
import '../../data/models/week_summary.dart';
import '../../data/repositories/progress_repository.dart';

/// Cette semaine (jusqu'à aujourd'hui) comparée à la semaine d'avant :
/// étoiles, routines et parties.
typedef WeekComparison = ({
  SummaryIndicator stars,
  SummaryIndicator routines,
  SummaryIndicator games,
});

WeekComparison compareWeeks(List<Progress> all, DateTime today) {
  final week = weekStart(today);
  final now = ProgressStats.forWeek(all, week);
  final before = ProgressStats.forWeek(
    all,
    week.subtract(const Duration(days: 7)),
  );
  return (
    stars: SummaryIndicator(now.weekStars, before.weekStars),
    routines: SummaryIndicator(now.routinesDone, before.routinesDone),
    games: SummaryIndicator(now.gamesPlayed, before.gamesPlayed),
  );
}

/// Une ligne de pastilles « ★ 12 ↑3 · Routines 5 ↓1 · Parties 4 = » pour
/// la carte d'un enfant suivi par le thérapeute.
class WeekCompareRow extends StatelessWidget {
  const WeekCompareRow({super.key, required this.all});

  final List<Progress> all;

  @override
  Widget build(BuildContext context) {
    final c = compareWeeks(all, DateTime.now());
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _Chip(
          icon: Icons.star_rounded,
          label: 'therapist.compare.stars'.tr(),
          indicator: c.stars,
        ),
        _Chip(
          icon: Icons.wb_sunny_outlined,
          label: 'therapist.compare.routines'.tr(),
          indicator: c.routines,
        ),
        _Chip(
          icon: Icons.extension_outlined,
          label: 'therapist.compare.games'.tr(),
          indicator: c.games,
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.label,
    required this.indicator,
  });

  final IconData icon;
  final String label;
  final SummaryIndicator indicator;

  @override
  Widget build(BuildContext context) {
    final delta = indicator.delta;
    final (arrow, color) = delta > 0
        ? (Icons.arrow_upward_rounded, ParentColors.green)
        : delta < 0
        ? (Icons.arrow_downward_rounded, ParentColors.amber)
        : (Icons.remove_rounded, ParentColors.textMuted);
    final compared = delta > 0
        ? 'therapist.compare.more'.tr(args: ['$delta'])
        : delta < 0
        ? 'therapist.compare.less'.tr(args: ['${-delta}'])
        : 'therapist.compare.same'.tr();
    return Semantics(
      label: '$label : ${indicator.value}, $compared',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: ParentColors.pictoBackground,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: ParentColors.textMuted),
              const SizedBox(width: 4),
              Text(
                '${indicator.value}',
                style: ParentTheme.body(13, weight: FontWeight.w700),
              ),
              const SizedBox(width: 2),
              Icon(arrow, size: 14, color: color),
              if (delta != 0)
                Text(
                  '${delta.abs()}',
                  style: ParentTheme.body(
                    12,
                    weight: FontWeight.w600,
                    color: color,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
