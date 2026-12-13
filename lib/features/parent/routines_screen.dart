import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/progress.dart';
import '../../data/models/routine.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/seed/base_pictograms.dart';
import '../../data/seed/routine_templates.dart';
import '../library/share_template_dialog.dart';
import 'space/parent_space_widgets.dart';
import '../../core/widgets/skeleton.dart';

/// Onglet « Routines » : les routines de l'enfant actif, rangées par
/// moment de la journée, avec leurs étapes, leur rappel et combien de fois
/// elles ont été faites cette semaine.
class RoutinesScreen extends ConsumerStatefulWidget {
  const RoutinesScreen({super.key});

  @override
  ConsumerState<RoutinesScreen> createState() => _RoutinesScreenState();
}

class _RoutinesScreenState extends ConsumerState<RoutinesScreen> {
  /// Moment affiché, ou `null` pour tous.
  String? _moment;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _delete(Routine routine) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('parent.deleteRoutineTitle'.tr(args: [routine.name])),
        content: Text('parent.deleteRoutineConfirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('parent.deleteRoutine'.tr()),
          ),
        ],
      ),
    );
    final repository = ref.read(routineRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (confirmed != true || repository == null || child == null) return;
    try {
      await repository.deleteRoutine(child.id, routine.id);
    } catch (_) {
      if (mounted) _showMessage('parent.deleteRoutineError'.tr());
    }
  }

  Future<void> _duplicate(Routine routine) async {
    final repository = ref.read(routineRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    final name = 'space.routines.copyName'.tr(args: [routine.name]);
    try {
      await repository.duplicateRoutine(child.id, routine, name);
      if (mounted) _showMessage('space.routines.duplicated'.tr(args: [name]));
    } catch (_) {
      if (mounted) _showMessage('space.routines.saveError'.tr());
    }
  }

  Future<void> _addTemplate() async {
    final template = await showModalBottomSheet<RoutineTemplate>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _TemplatesSheet(),
    );
    final repository = ref.read(routineRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (template == null || repository == null || child == null) return;
    final pictograms = ref.read(pictogramsProvider).value ?? const [];
    final name = 'space.templates.${template.id}'.tr();
    try {
      await repository.addFromTemplate(
        child.id,
        template.toRoutine(name),
        template.missingPictograms({for (final p in pictograms) p.id}),
      );
      if (mounted) _showMessage('space.templates.added'.tr(args: [name]));
    } catch (_) {
      if (mounted) _showMessage('space.routines.saveError'.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    final routines = ref.watch(routinesProvider);
    final pictograms =
        ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
    final byId = {for (final p in pictograms) p.id: p};
    final progress = ref.watch(progressProvider).value ?? const <Progress>[];
    final week = weekStart(DateTime.now());
    final count = routines.value?.length ?? 0;

    return Scaffold(
      body: ParentPage(
        children: [
          PageHeader(
            title: 'space.nav.routines'.tr(),
            subtitle: child == null
                ? null
                : 'space.routines.count'.tr(args: [child.firstName, '$count']),
            action: child == null
                ? null
                : FilledButton.icon(
                    onPressed: () => context.push(AppRoutes.editRoutine),
                    icon: const Icon(Icons.add, size: 20),
                    label: Text('space.routines.new'.tr()),
                  ),
          ),
          const SizedBox(height: 12),
          if (child != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: _addTemplate,
                icon: const Icon(Icons.library_add_outlined, size: 20),
                label: Text('space.templates.button'.tr()),
              ),
            ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final moment in <String?>[null, ...routineMoments.keys])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text(
                        moment == null
                            ? 'space.routines.all'.tr()
                            : momentLabel(moment),
                      ),
                      selected: _moment == moment,
                      onSelected: (_) => setState(() => _moment = moment),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ...routines.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(32),
                child: SkeletonList(),
              ),
            ],
            error: (_, _) => [_Empty('parent.loadRoutinesError'.tr())],
            data: (list) {
              if (list.isEmpty) return [_Empty('parent.noRoutines'.tr())];
              final widgets = <Widget>[];
              for (final moment in routineMoments.keys) {
                if (_moment != null && _moment != moment) continue;
                final ofMoment = list.where((r) => r.moment == moment);
                if (ofMoment.isEmpty) continue;
                widgets
                  ..add(const SizedBox(height: 12))
                  ..add(Overline(momentLabel(moment)))
                  ..add(const SizedBox(height: 8));
                for (final routine in ofMoment) {
                  final timesThisWeek = progress
                      .where(
                        (p) =>
                            p.isRoutine &&
                            p.name == routine.name &&
                            !p.date.isBefore(week),
                      )
                      .length;
                  widgets
                    ..add(
                      _RoutineCard(
                        routine: routine,
                        pictogramsById: byId,
                        timesThisWeek: timesThisWeek,
                        onEdit: () =>
                            context.push(AppRoutes.editRoutine, extra: routine),
                        onDelete: () => _delete(routine),
                        onDuplicate: () => _duplicate(routine),
                        onShare: () =>
                            shareRoutineAsTemplate(context, ref, routine),
                      ),
                    )
                    ..add(const SizedBox(height: 12));
                }
              }
              return widgets;
            },
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: ParentTheme.body(15, color: ParentColors.textMuted),
      ),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.routine,
    required this.pictogramsById,
    required this.timesThisWeek,
    required this.onEdit,
    required this.onDelete,
    required this.onDuplicate,
    required this.onShare,
  });

  final Routine routine;
  final Map<String, Pictogram> pictogramsById;
  final int timesThisWeek;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final style = momentStyle(routine.moment);
    final arabic = context.locale.languageCode == 'ar';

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
                size: 42,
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
                      'space.routines.stepsMinutes'.tr(
                        args: [
                          '${routine.steps.length}',
                          '${routine.totalMinutes}',
                        ],
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: routine.reminder == null
                    ? ParentChip(
                        icon: Icons.alarm_off,
                        label: 'space.routines.noReminder'.tr(),
                        background: ParentColors.pictoBackground,
                        foreground: ParentColors.textMuted,
                      )
                    : ParentChip(icon: Icons.alarm, label: routine.reminder!),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              final columns = constraints.maxWidth >= 480 ? 7 : 5;
              final size =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final step in routine.steps)
                    SizedBox(
                      width: size,
                      child: Column(
                        children: [
                          Container(
                            width: size,
                            height: size,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: ParentColors.pictoBackground,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: _stepImage(
                              pictogramsById[step.pictogramId],
                              arabic,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${step.durationMinutes} ${'parent.minutes'.tr()}',
                            style: ParentTheme.body(
                              11.5,
                              color: ParentColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            children: [
              if (timesThisWeek > 0) ...[
                const Icon(Icons.check, size: 18, color: ParentColors.green),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  timesThisWeek > 0
                      ? 'space.routines.doneThisWeek'.tr(
                          args: ['$timesThisWeek'],
                        )
                      : 'space.routines.notDoneThisWeek'.tr(),
                  style: ParentTheme.body(
                    13,
                    weight: timesThisWeek > 0
                        ? FontWeight.w600
                        : FontWeight.w400,
                    color: timesThisWeek > 0
                        ? ParentColors.green
                        : ParentColors.textMuted,
                  ),
                ),
              ),
              OutlinedButton(
                onPressed: onEdit,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                child: Text('common.edit'.tr()),
              ),
              const SizedBox(width: 4),
              PopupMenuButton<String>(
                tooltip: 'space.more'.tr(),
                icon: const Icon(Icons.more_vert),
                onSelected: (value) => switch (value) {
                  'duplicate' => onDuplicate(),
                  'share' => onShare(),
                  _ => onDelete(),
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'duplicate',
                    child: Text('space.routines.duplicate'.tr()),
                  ),
                  PopupMenuItem(
                    value: 'share',
                    child: Text('library.share.action'.tr()),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'parent.deleteRoutine'.tr(),
                      style: const TextStyle(color: ParentColors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepImage(Pictogram? pictogram, bool arabic) {
    if (pictogram == null) {
      return const Icon(
        Icons.image_not_supported_outlined,
        color: ParentColors.textMuted,
      );
    }
    return Semantics(
      label: arabic ? pictogram.labelAr : pictogram.labelFr,
      image: true,
      child: PictogramImage(pictogram.image),
    );
  }
}

/// Les 4 routines modèles : le parent en choisit une, elle est ajoutée en
/// un appui (et reste modifiable).
class _TemplatesSheet extends StatelessWidget {
  const _TemplatesSheet();

  @override
  Widget build(BuildContext context) {
    final images = {for (final p in basePictograms) p.id: p.image};
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('space.templates.title'.tr(), style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'space.templates.intro'.tr(),
              style: ParentTheme.body(14, color: ParentColors.textMuted),
            ),
            const SizedBox(height: 12),
            for (final template in routineTemplates) ...[
              ParentCard(
                onTap: () => Navigator.of(context).pop(template),
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'space.templates.${template.id}'.tr(),
                            style: ParentTheme.body(
                              16,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${momentLabel(template.moment)} · '
                            '${'space.templates.steps'.tr(args: ['${template.steps.length}'])}',
                            style: textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final step in template.steps)
                                SizedBox.square(
                                  dimension: 34,
                                  child: PictogramImage(
                                    images[step.pictogramId] ?? '',
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.add_circle_outline),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
