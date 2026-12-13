import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/parent_theme.dart';
import '../../../app/router.dart';
import '../../../core/pictogram_image.dart';
import '../../../core/widgets/missing_voice_card.dart';
import '../../../data/models/child.dart';
import '../../../data/models/pictogram.dart';
import '../../../data/models/progress.dart';
import '../../../data/models/routine.dart';
import '../../../data/repositories/badge_repository.dart';
import '../../../data/repositories/child_repository.dart';
import '../../../data/repositories/message_repository.dart';
import '../../../data/repositories/notes_repository.dart';
import '../../../data/repositories/pictogram_repository.dart';
import '../../../data/repositories/progress_repository.dart';
import '../../../data/repositories/routine_repository.dart';
import '../../album/new_badges_card.dart';
import '../../goals/goals_screen.dart';
import '../../messages/messages_screen.dart';
import '../../notes/notes_screen.dart';
import '../../progress/activity_tile.dart';
import '../../progress/csv_export.dart';
import '../../progress/progress_pdf.dart' deferred as pdf_report;
import '../../progress/report_extras.dart';
import '../../search/parent_search_screen.dart';
import '../../summary/week_summary_card.dart';
import '../auth_service.dart';
import '../child_actions.dart';
import '../../setup/setup_suggestion_card.dart';
import '../co_parents_screen.dart';
import 'parent_space_widgets.dart';
import 'widget_install_card.dart';
import '../../../core/widgets/skeleton.dart';

/// Onglet « Accueil » : le tableau de bord du parent. La routine du
/// moment, les étoiles, la semaine en un coup d'œil, les actions rapides
/// et les dernières activités.
class DashboardTab extends ConsumerWidget {
  const DashboardTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parent = ref.watch(currentParentProvider).value;
    final childrenAsync = ref.watch(childrenProvider);
    final child = ref.watch(selectedChildProvider);
    final textTheme = Theme.of(context).textTheme;

    return ParentPage(
      children: [
        Row(
          children: [
            const Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ChildSwitcherButton(),
              ),
            ),
            const SizedBox(width: 8),
            const SyncStatusChip(),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'space.childSpace'.tr(),
              icon: const Icon(Icons.child_care_outlined),
              onPressed: () => context.go(AppRoutes.home),
            ),
          ],
        ),
        if (child != null) ...[
          const SizedBox(height: 14),
          const ParentSearchBar(),
        ],
        const SizedBox(height: 20),
        Text(
          parent == null || parent.name.isEmpty
              ? 'space.greetingNoName'.tr()
              : 'space.greeting'.tr(args: [parent.name.split(' ').first]),
          style: textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        if (child != null)
          Text(
            'space.subtitle'.tr(args: [child.firstName]),
            style: ParentTheme.body(15, color: ParentColors.textMuted),
          ),
        const SizedBox(height: 20),
        if (child != null)
          const MissingVoiceCard(padding: EdgeInsets.only(bottom: 20)),
        if (childrenAsync.isLoading && child == null)
          const Padding(padding: EdgeInsets.all(32), child: SkeletonList())
        else if (child == null)
          const _WelcomeCard()
        else
          _ChildDashboard(child: child),
      ],
    );
  }
}

/// Aucun enfant encore : invitation à créer son profil.
class _WelcomeCard extends ConsumerWidget {
  const _WelcomeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ParentCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const IconBadge(icon: Icons.child_care_outlined, size: 56),
          const SizedBox(height: 16),
          Text(
            'space.noChildTitle'.tr(),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'space.noChildText'.tr(),
            textAlign: TextAlign.center,
            style: ParentTheme.body(15, color: ParentColors.textMuted),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => addChild(context, ref),
            icon: const Icon(Icons.add),
            label: Text('space.addChild'.tr()),
          ),
          const SizedBox(height: 8),
          // Le deuxième parent rejoint l'enfant déjà créé par l'autre.
          TextButton.icon(
            onPressed: () => showJoinChildDialog(context),
            icon: const Icon(Icons.vpn_key_outlined),
            label: Text('parent.coParent.join'.tr()),
          ),
        ],
      ),
    );
  }
}

class _ChildDashboard extends ConsumerWidget {
  const _ChildDashboard({required this.child});

  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(progressProvider).value ?? const <Progress>[];
    final week = weekStart(DateTime.now());
    final stats = ProgressStats.forWeek(all, week);
    final ChildKey key = (parentId: child.parentId, childId: child.id);
    final unread = ref.watch(unreadNotesCountProvider(key));
    final dataKey = ref.watch(selectedChildKeyProvider) ?? key;
    final replies = ref.watch(newRepliesCountProvider(dataKey));
    final newBadges = ref.watch(unseenBadgesProvider).length;

    void openTab(ParentTab tab) =>
        ref.read(parentTabProvider.notifier).show(tab);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (child.setup == null) SetupSuggestionCard(child: child),
        NewBadgesCard(childName: child.firstName),
        WeekSummaryCard(child: child),
        const SizedBox(height: 12),
        _TodayCard(all: all, onOpenRoutines: () => openTab(ParentTab.routines)),
        const SizedBox(height: 12),
        const WidgetInstallCard(),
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
                onAction: () => openTab(ParentTab.progress),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: MiniWeekBars(starsPerDay: stats.starsPerDay, week: week),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SectionHeader(title: 'space.quickActions'.tr()),
        const SizedBox(height: 10),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          // Hauteur fixe : assez pour l'icône et deux lignes de texte. Sur
          // tablette, quatre actions par ligne.
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: MediaQuery.sizeOf(context).width >= 720 ? 4 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 118,
          ),
          children: [
            _QuickAction(
              icon: Icons.mark_chat_unread_outlined,
              label: 'messages.open'.tr(),
              badge: replies,
              onTap: () => openMessages(
                context,
                dataKey,
                childName: child.firstName,
                language: child.language,
              ),
            ),
            _QuickAction(
              icon: Icons.add_photo_alternate_outlined,
              label: 'space.addPictogram'.tr(),
              onTap: () => context.push(AppRoutes.addPictogram),
            ),
            _QuickAction(
              icon: Icons.print_outlined,
              label: 'cards.open'.tr(),
              onTap: () => context.push(AppRoutes.printCards),
            ),
            _QuickAction(
              icon: Icons.edit_calendar_outlined,
              label: 'space.createRoutine'.tr(),
              onTap: () => context.push(AppRoutes.editRoutine),
            ),
            _QuickAction(
              icon: Icons.auto_stories_outlined,
              label: 'stories.parent.title'.tr(),
              onTap: () => context.push(AppRoutes.parentStories),
            ),
            _QuickAction(
              icon: Icons.brush_outlined,
              label: 'drawing.parent.title'.tr(),
              onTap: () => context.push(AppRoutes.parentDrawings),
            ),
            _QuickAction(
              icon: Icons.photo_album_outlined,
              label: 'album.open'.tr(),
              badge: newBadges,
              onTap: () => context.push(AppRoutes.parentAlbum),
            ),
            _QuickAction(
              icon: Icons.local_library_outlined,
              label: 'library.open'.tr(),
              onTap: () => context.push(AppRoutes.library),
            ),
            _QuickAction(
              icon: Icons.forum_outlined,
              label: 'notes.open'.tr(),
              badge: unread,
              onTap: () => openNotes(context, key, child.firstName),
            ),
            _QuickAction(
              icon: Icons.flag_outlined,
              label: 'goals.open'.tr(),
              onTap: () => openGoals(context, key, child.firstName),
            ),
            _QuickAction(
              icon: Icons.chat_bubble_outline_rounded,
              label: 'communication.parent.title'.tr(),
              onTap: () => context.push(AppRoutes.parentSentences),
            ),
            _QuickAction(
              icon: Icons.touch_app_outlined,
              label: 'boards.parent.title'.tr(),
              onTap: () => context.push(AppRoutes.parentChoices),
            ),
            _QuickAction(
              icon: Icons.onetwothree_rounded,
              label: 'games.counting.parent.open'.tr(),
              onTap: () => context.push(AppRoutes.countingSettings),
            ),
            _QuickAction(
              icon: Icons.dashboard_customize_outlined,
              label: 'space.homeLayout.open'.tr(),
              onTap: () => context.push(AppRoutes.homeLayout),
            ),
            _QuickAction(
              icon: Icons.event_note_outlined,
              label: 'agenda.open'.tr(),
              onTap: () => context.push(AppRoutes.agenda),
            ),
            _QuickAction(
              icon: Icons.family_restroom_outlined,
              label: 'parent.coParent.open'.tr(),
              onTap: () => context.push(AppRoutes.coParents),
            ),
            _QuickAction(
              icon: Icons.person_add_alt_1_outlined,
              label: 'space.inviteTherapist'.tr(),
              onTap: () => context.push(AppRoutes.therapists),
            ),
            _QuickAction(
              icon: Icons.table_view_outlined,
              label: 'export.open'.tr(),
              onTap: () => showCsvExport(
                context,
                childKey: key,
                childName: child.firstName,
              ),
            ),
            _QuickAction(
              icon: Icons.picture_as_pdf_outlined,
              label: 'space.exportPdf'.tr(),
              onTap: () async {
                await pdf_report.loadLibrary();
                if (!context.mounted) return;
                await pdf_report.exportWeekPdf(
                  context,
                  childName: child.firstName,
                  all: all,
                  week: week,
                  loadExtras: () => loadReportExtras(
                    ref,
                    key: key,
                    week: week,
                    all: all,
                    child: child,
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 24),
        SectionHeader(
          title: 'space.recentActivity'.tr(),
          action: all.isEmpty ? null : 'space.seeAll'.tr(),
          onAction: () => openTab(ParentTab.progress),
        ),
        const SizedBox(height: 10),
        ActivityList(
          activities: ProgressStats.latest(all, count: 3),
          emptyText: 'space.noActivity'.tr(),
        ),
      ],
    );
  }
}

/// « Aujourd'hui » : la routine du moment, ses étapes faites, et les
/// étoiles gagnées aujourd'hui.
class _TodayCard extends ConsumerWidget {
  const _TodayCard({required this.all, required this.onOpenRoutines});

  final List<Progress> all;
  final VoidCallback onOpenRoutines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider).value ?? const <Routine>[];
    final pictograms =
        ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
    final byId = {for (final p in pictograms) p.id: p};
    final arabic = context.locale.languageCode == 'ar';
    final now = DateTime.now();
    final routine = routineForNow(routines, now);
    final starsToday = ProgressStats.sumStars([
      for (final p in all)
        if (p.date.year == now.year &&
            p.date.month == now.month &&
            p.date.day == now.day)
          p,
    ]);

    final done = routine == null
        ? 0
        : [
            ref.watch(routineStepsDoneProvider(routine.id)).value ?? 0,
            routine.stepsDoneOn(now),
          ].reduce((a, b) => a > b ? a : b).clamp(0, routine.steps.length);
    final total = routine?.steps.length ?? 0;
    final finished = total > 0 && done >= total;
    final nextStep = routine == null || finished
        ? null
        : byId[routine.steps[done].pictogramId];
    String label(Pictogram p) => arabic ? p.labelAr : p.labelFr;

    return ParentCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Overline('space.today'.tr())),
              if (routine?.reminder != null)
                Flexible(
                  child: ParentChip(
                    icon: Icons.alarm,
                    label: 'space.reminderAt'.tr(args: [routine!.reminder!]),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (routine == null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'space.noRoutineToday'.tr(),
                    style: ParentTheme.body(15, color: ParentColors.textMuted),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: () => context.push(AppRoutes.editRoutine),
                  child: Text('space.createRoutine'.tr()),
                ),
              ],
            )
          else
            Row(
              children: [
                _ProgressRing(done: done, total: total),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        routine.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ParentTheme.body(17, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        finished
                            ? 'space.routineDone'.tr()
                            : done == 0
                            ? 'space.notStarted'.tr()
                            : 'space.nextStep'.tr(
                                args: [nextStep == null ? '' : label(nextStep)],
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ParentTheme.body(
                          14,
                          color: finished
                              ? ParentColors.green
                              : ParentColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (index, step) in routine.steps.indexed)
                            _StepThumb(
                              pictogram: byId[step.pictogramId],
                              done: index < done,
                              current: index == done,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(
                Icons.star_rounded,
                color: ParentColors.star,
                size: 22,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'space.starsToday'.tr(args: ['$starsToday']),
                  style: ParentTheme.body(14, weight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                onPressed: onOpenRoutines,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: Text('space.nav.routines'.tr()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'space.stepsDone'.tr(args: ['$done', '$total']),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 76,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: total == 0 ? 0 : done / total,
              strokeWidth: 8,
              strokeCap: StrokeCap.round,
              color: ParentColors.accent,
              backgroundColor: ParentColors.accentSoft,
            ),
            Center(child: Text('$done/$total', style: ParentTheme.display(18))),
          ],
        ),
      ),
    );
  }
}

class _StepThumb extends StatelessWidget {
  const _StepThumb({
    required this.pictogram,
    required this.done,
    required this.current,
  });

  final Pictogram? pictogram;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final pictogram = this.pictogram;
    return Opacity(
      opacity: done ? 0.45 : 1,
      child: Container(
        width: 32,
        height: 32,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: current ? Colors.white : ParentColors.pictoBackground,
          borderRadius: BorderRadius.circular(8),
          border: current
              ? Border.all(color: ParentColors.accent, width: 2)
              : null,
        ),
        child: pictogram == null
            ? const Icon(Icons.image_not_supported_outlined, size: 16)
            : PictogramImage(pictogram.image),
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

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Nombre affiché en pastille sur l'icône (0 = pas de pastille).
  final int badge;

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
            child: IconBadge(icon: icon, size: 38),
          ),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ParentTheme.body(14, weight: FontWeight.w600, height: 1.3),
          ),
        ],
      ),
    );
  }
}
