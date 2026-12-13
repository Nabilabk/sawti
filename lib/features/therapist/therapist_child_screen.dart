import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/models/child.dart';
import '../../data/models/goal.dart';
import '../../data/models/mood.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/repositories/goals_repository.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/stats_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import '../goals/goals_screen.dart';
import '../messages/messages_screen.dart';
import '../notes/notes_screen.dart';
import '../drawing/drawing_gallery.dart';
import '../progress/csv_export.dart';
import 'week_compare.dart';
import '../parent/space/parent_space_widgets.dart';
import '../../core/widgets/deferred_screen.dart';
import '../progress/advanced_stats_screen.dart' deferred as advanced_stats;
import '../progress/mood_looks.dart';
import '../progress/progress_screen.dart' deferred as progress;
import '../../core/widgets/skeleton.dart';

/// Fiche d'un enfant pour le thérapeute, dans le style de l'espace
/// parent : profil et humeur du jour, chiffres de la semaine, accès au
/// suivi (notes, objectifs, statistiques, progrès), objectifs en cours et
/// routines (lecture seule).
class TherapistChildScreen extends ConsumerWidget {
  const TherapistChildScreen({super.key, required this.child});

  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ChildKey key = (parentId: child.parentId, childId: child.id);
    final week = weekStart(DateTime.now());
    final all = ref.watch(childProgressProvider(key)).value ?? const [];
    final stats = ProgressStats.forWeek(all, week);
    final unread = ref.watch(unreadNotesCountProvider(key));
    final goals =
        ref.watch(weekGoalsProvider((child: key, week: week))).value ??
        const <Goal>[];
    final reached = goals.where((g) => g.reached).length;
    final wide = MediaQuery.sizeOf(context).width >= 720;

    void open(Widget screen) => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => ParentSpace(child: screen)));

    return Scaffold(
      appBar: AppBar(title: Text(child.firstName)),
      body: ParentPage(
        children: [
          _ProfileCard(child: child, childKey: key),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Kpi(
                  value: '${stats.weekStars}',
                  label: 'space.weekStars'.tr(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Kpi(
                  value: '${stats.routinesDone}',
                  label: 'space.routinesDone'.tr(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Kpi(
                  value: '${stats.gamesPlayed}',
                  label: 'space.gamesPlayed'.tr(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ParentCard(
            padding: const EdgeInsets.fromLTRB(18, 8, 10, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: 'space.thisWeek'.tr(),
                  action: 'space.seeProgress'.tr(),
                  onAction: () => open(
                    DeferredScreen(
                      load: () => progress.loadLibrary(),
                      builder: () => progress.ProgressScreen(
                        childKey: key,
                        childName: child.firstName,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'therapist.compare.title'.tr(),
                  style: ParentTheme.body(13, color: ParentColors.textMuted),
                ),
                const SizedBox(height: 6),
                WeekCompareRow(all: all),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: MiniWeekBars(
                    starsPerDay: stats.starsPerDay,
                    week: week,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SectionHeader(title: 'therapist.followUp'.tr()),
          const SizedBox(height: 10),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: wide ? 4 : 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: 132,
            ),
            children: [
              _ActionTile(
                icon: Icons.forum_outlined,
                background: ParentColors.purpleSoft,
                foreground: ParentColors.purple,
                title: 'notes.open'.tr(),
                subtitle: unread > 0
                    ? 'notes.newBadge'.plural(unread)
                    : 'therapist.notesHint'.tr(),
                highlight: unread > 0,
                badge: unread,
                onTap: () => openNotes(context, key, child.firstName),
              ),
              _ActionTile(
                icon: Icons.mark_chat_unread_outlined,
                title: 'messages.open'.tr(),
                subtitle: 'messages.therapist_hint'.tr(),
                onTap: () => openMessages(
                  context,
                  key,
                  childName: child.firstName,
                  language: child.language,
                ),
              ),
              _ActionTile(
                icon: Icons.flag_outlined,
                background: ParentColors.greenSoft,
                foreground: ParentColors.green,
                title: 'goals.open'.tr(),
                subtitle: goals.isEmpty
                    ? 'therapist.noGoals'.tr()
                    : 'therapist.goalsSummary'.tr(
                        args: ['$reached', '${goals.length}'],
                      ),
                onTap: () => openGoals(context, key, child.firstName),
              ),
              _ActionTile(
                icon: Icons.show_chart,
                title: 'stats.open'.tr(),
                subtitle: 'therapist.statsHint'.tr(),
                onTap: () async {
                  await advanced_stats.loadLibrary();
                  if (context.mounted) {
                    await advanced_stats.openAdvancedStats(
                      context,
                      key,
                      child.firstName,
                    );
                  }
                },
              ),
              _ActionTile(
                icon: Icons.insights,
                background: ParentColors.amberSoft,
                foreground: ParentColors.amber,
                title: 'space.nav.progress'.tr(),
                subtitle: 'therapist.progressHint'.tr(),
                onTap: () => open(
                  DeferredScreen(
                    load: () => progress.loadLibrary(),
                    builder: () => progress.ProgressScreen(
                      childKey: key,
                      childName: child.firstName,
                    ),
                  ),
                ),
              ),
              _ActionTile(
                icon: Icons.table_view_outlined,
                background: ParentColors.greenSoft,
                foreground: ParentColors.green,
                title: 'export.open'.tr(),
                subtitle: 'export.hint'.tr(),
                onTap: () => showCsvExport(
                  context,
                  childKey: key,
                  childName: child.firstName,
                ),
              ),
              _ActionTile(
                icon: Icons.brush_outlined,
                background: ParentColors.purpleSoft,
                foreground: ParentColors.purple,
                title: 'drawing.parent.title'.tr(),
                subtitle: 'drawing.parent.therapist_hint'.tr(),
                onTap: () => open(
                  ParentGalleryScreen(
                    childKey: key,
                    childName: child.firstName,
                  ),
                ),
              ),
            ],
          ),
          if (goals.isNotEmpty) ...[
            const SizedBox(height: 24),
            SectionHeader(
              title: 'goals.open'.tr(),
              action: 'therapist.manage'.tr(),
              onAction: () => openGoals(context, key, child.firstName),
            ),
            const SizedBox(height: 10),
            for (final goal in goals.take(3)) ...[
              GoalCard(goal: goal),
              const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 24),
          SectionHeader(title: 'therapist.routines'.tr()),
          const SizedBox(height: 10),
          _Routines(childKey: key),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline,
                size: 18,
                color: ParentColors.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'therapist.readOnly'.tr(),
                  style: ParentTheme.body(
                    13,
                    color: ParentColors.textMuted,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Avatar, prénom, âge, « Lecture seule » et l'humeur du jour.
class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.child, required this.childKey});

  final Child child;
  final ChildKey childKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moods = ref.watch(childMoodsProvider(childKey)).value ?? const [];
    final todayKey = Mood.dateKey(DateTime.now());
    final today = moods.where((m) => m.date == todayKey).firstOrNull;
    final look = today == null ? null : moodLooks[today.mood];

    return ParentCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ChildAvatar(
                firstName: child.firstName,
                photo: child.photo,
                avatar: child.avatar,
                radius: 34,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.firstName,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'therapist.childAge'.tr(args: ['${child.age}']),
                      style: ParentTheme.body(
                        14,
                        color: ParentColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ParentChip(
                      icon: Icons.visibility_outlined,
                      label: 'therapist.readOnlyChip'.tr(),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            children: [
              if (look != null)
                Container(
                  width: 36,
                  height: 36,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: look.color.withValues(alpha: 0.18),
                    border: Border.all(color: look.color, width: 2),
                  ),
                  child: PictogramImage(look.image),
                )
              else
                const IconBadge(icon: Icons.mood_outlined, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${'therapist.todayMood'.tr()}\n',
                        style: ParentTheme.body(
                          12.5,
                          color: ParentColors.textMuted,
                        ),
                      ),
                      TextSpan(
                        text: today == null
                            ? 'therapist.noMoodToday'.tr()
                            : 'calm.mood_${today.mood}'.tr(),
                        style: ParentTheme.body(15, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: ParentTheme.display(22)),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ParentTheme.body(
              12.5,
              color: ParentColors.textMuted,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// Une carte du « Suivi » : icône colorée, titre et une ligne d'état.
class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.background = ParentColors.accentSoft,
    this.foreground = ParentColors.ink,
    this.badge = 0,
    this.highlight = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color background;
  final Color foreground;
  final int badge;

  /// Ligne d'état en couleur (par exemple des notes non lues).
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Badge(
            isLabelVisible: badge > 0,
            label: Text('$badge'),
            child: IconBadge(
              icon: icon,
              size: 38,
              background: background,
              foreground: foreground,
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: ParentTheme.body(
                  14.5,
                  weight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ParentTheme.body(
                  12.5,
                  weight: highlight ? FontWeight.w600 : FontWeight.w400,
                  color: highlight
                      ? ParentColors.purple
                      : ParentColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Les routines de l'enfant, comme dans l'onglet Routines du parent (sans
/// bouton de modification).
class _Routines extends ConsumerWidget {
  const _Routines({required this.childKey});

  final ChildKey childKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(childRoutinesProvider(childKey));
    final pictograms =
        ref.watch(childPictogramsProvider(childKey)).value ??
        const <Pictogram>[];
    final byId = {for (final p in pictograms) p.id: p};
    final arabic = context.locale.languageCode == 'ar';

    return routines.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: SkeletonList(),
      ),
      error: (_, _) => Text('parent.loadRoutinesError'.tr()),
      data: (list) {
        if (list.isEmpty) {
          return Text(
            'therapist.noRoutines'.tr(),
            style: ParentTheme.body(14, color: ParentColors.textMuted),
          );
        }
        return Column(
          children: [
            for (final routine in list) ...[
              _RoutineCard(routine: routine, byId: byId, arabic: arabic),
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.routine,
    required this.byId,
    required this.arabic,
  });

  final Routine routine;
  final Map<String, Pictogram> byId;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final style = momentStyle(routine.moment);
    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(
                icon: style.icon,
                background: style.background,
                foreground: style.foreground,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      routine.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.body(16, weight: FontWeight.w600),
                    ),
                    Text(
                      '${momentLabel(routine.moment)} · '
                      '${'space.routines.stepsMinutes'.tr(args: ['${routine.steps.length}', '${routine.totalMinutes}'])}',
                      style: ParentTheme.body(
                        13,
                        color: ParentColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final step in routine.steps)
                _StepThumb(
                  pictogram: byId[step.pictogramId],
                  minutes: step.durationMinutes,
                  arabic: arabic,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepThumb extends StatelessWidget {
  const _StepThumb({
    required this.pictogram,
    required this.minutes,
    required this.arabic,
  });

  final Pictogram? pictogram;
  final int minutes;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final pictogram = this.pictogram;
    final label = pictogram == null
        ? ''
        : (arabic ? pictogram.labelAr : pictogram.labelFr);
    return Semantics(
      label: '$label, $minutes ${'parent.minutes'.tr()}',
      excludeSemantics: true,
      child: SizedBox(
        width: 64,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: ParentColors.pictoBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: pictogram == null
                  ? const Icon(
                      Icons.image_not_supported_outlined,
                      color: ParentColors.textMuted,
                    )
                  : PictogramImage(pictogram.image),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: ParentTheme.body(11.5),
            ),
            Text(
              '$minutes ${'parent.minutes'.tr()}',
              style: ParentTheme.body(11, color: ParentColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
