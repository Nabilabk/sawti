import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/widgets/offline_banner.dart';
import '../../core/widgets/soft_dialog.dart';
import '../../data/local/local_cache.dart';
import '../../data/models/goal.dart';
import '../../data/models/story.dart';
import '../../data/repositories/goals_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/story_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import '../../data/sync/sync_service.dart';
import '../games/game_type.dart';
import '../help/help_button.dart';
import '../help/help_topics.dart';
import '../notes/notes_screen.dart';
import '../parent/auth_service.dart';
import '../parent/space/parent_space_widgets.dart';
import '../progress/progress_labels.dart';

/// Les histoires d'un enfant précis (pour choisir la cible d'un objectif).
final _childStoriesProvider = StreamProvider.family<List<Story>, ChildKey>((
  ref,
  key,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return StoryRepository(
    FirebaseFirestore.instance,
    key.parentId.isEmpty ? user.uid : key.parentId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  ).watchStories(key.childId);
});

/// Écran « Objectifs de la semaine » (parent et thérapeute) : la liste
/// des objectifs avec leur barre d'avancement ; ajouter, modifier,
/// supprimer. Un objectif atteint donne 3 étoiles bonus à l'enfant.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({
    super.key,
    required this.childKey,
    required this.childName,
  });

  final ChildKey childKey;
  final String childName;

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  DateTime _week = weekStart(DateTime.now());

  GoalsKey get _key => (child: widget.childKey, week: _week);

  GoalsRepository? get _repository =>
      ref.read(goalsRepositoryProvider(widget.childKey.parentId));

  void _moveWeek(int weeks) {
    setState(() {
      _week = DateTime(_week.year, _week.month, _week.day + 7 * weeks);
    });
  }

  Future<void> _edit(List<Goal> current, [Goal? goal]) async {
    final uid = ref.read(authStateProvider).value?.uid ?? '';
    final result = await showDialog<Goal>(
      context: context,
      builder: (_) => Theme(
        data: ParentTheme.light,
        child: _GoalDialog(
          childKey: widget.childKey,
          initial:
              goal ??
              Goal(
                id: '',
                type: goalTypeRoutine,
                target: '',
                count: 3,
                authorId: uid,
              ),
        ),
      ),
    );
    if (result == null) return;
    await _repository?.saveGoal(
      widget.childKey.childId,
      _week,
      current,
      result,
    );
  }

  Future<void> _delete(List<Goal> current, Goal goal) async {
    final confirmed = await showSoftDialog(
      context: context,
      title: 'goals.deleteTitle'.tr(),
      confirmLabel: 'goals.delete'.tr(),
      cancelLabel: 'common.cancel'.tr(),
    );
    if (!confirmed) return;
    await _repository?.deleteGoal(
      widget.childKey.childId,
      _week,
      current,
      goal.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final goals = ref.watch(weekGoalsProvider(_key));
    final current = goals.value ?? const <Goal>[];
    final locale = context.locale.toString();
    final lastDay = DateTime(_week.year, _week.month, _week.day + 6);
    final isPast = _week.isBefore(weekStart(DateTime.now()));

    return Scaffold(
      appBar: AppBar(
        title: Text('goals.title'.tr(args: [widget.childName])),
        actions: const [HelpButton(topic: HelpTopic.goals)],
      ),
      floatingActionButton: isPast
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(current),
              icon: const Icon(Icons.add),
              label: Text('goals.add'.tr()),
            ),
      body: ParentPage(
        children: [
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
                  onPressed: () => _moveWeek(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'goals.intro'.tr(args: ['$goalBonusStars']),
            style: ParentTheme.body(14, color: ParentColors.textMuted),
          ),
          const SizedBox(height: 16),
          ...goals.when(
            loading: () => const [Center(child: CircularProgressIndicator())],
            error: (error, _) => [
              LoadErrorView(
                error: error,
                messageKey: 'goals.loadError',
                onRetry: () => ref.invalidate(weekGoalsProvider(_key)),
              ),
            ],
            data: (list) => list.isEmpty
                ? [
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'goals.empty'.tr(),
                        textAlign: TextAlign.center,
                        style: ParentTheme.body(
                          15,
                          color: ParentColors.textMuted,
                        ),
                      ),
                    ),
                  ]
                : [
                    for (final goal in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: GoalCard(
                          goal: goal,
                          onEdit: isPast ? null : () => _edit(list, goal),
                          onDelete: () => _delete(list, goal),
                        ),
                      ),
                    const SizedBox(height: 72),
                  ],
          ),
        ],
      ),
    );
  }
}

/// Icône d'un type d'objectif.
IconData goalIcon(String type) => switch (type) {
  goalTypeGame => Icons.extension_outlined,
  goalTypeStory => Icons.menu_book_outlined,
  goalTypeCounting => Icons.onetwothree_rounded,
  goalTypeLetters => Icons.abc_rounded,
  goalTypeSequence => Icons.format_list_numbered_rounded,
  _ => Icons.wb_sunny_outlined,
};

/// Un objectif : type, cible, barre d'avancement « 2 / 5 » et, s'il est
/// atteint, « +3 étoiles ».
class GoalCard extends StatelessWidget {
  const GoalCard({super.key, required this.goal, this.onEdit, this.onDelete});

  final Goal goal;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(
                icon: goalIcon(goal.type),
                size: 36,
                background: goal.reached
                    ? ParentColors.greenSoft
                    : ParentColors.accentSoft,
                foreground: goal.reached
                    ? ParentColors.green
                    : ParentColors.ink,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'goals.types.${goal.type}'.tr(),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      goalTargetLabel(goal.type, goal.target),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.body(15, weight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (onEdit != null || onDelete != null)
                PopupMenuButton<String>(
                  onSelected: (value) =>
                      value == 'edit' ? onEdit?.call() : onDelete?.call(),
                  itemBuilder: (context) => [
                    if (onEdit != null)
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('goals.edit'.tr()),
                      ),
                    if (onDelete != null)
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('goals.delete'.tr()),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    label: 'goals.progress'.tr(
                      args: ['${goal.done}', '${goal.count}'],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: goal.ratio,
                        minHeight: 10,
                        color: goal.reached
                            ? ParentColors.green
                            : ParentColors.accent,
                        backgroundColor: ParentColors.divider,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${goal.done.clamp(0, goal.count)} / ${goal.count}',
                  style: ParentTheme.body(14, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
          if (goal.reached) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ParentChip(
                icon: Icons.star_rounded,
                label: 'goals.reached'.tr(args: ['$goalBonusStars']),
                background: ParentColors.greenSoft,
                foreground: ParentColors.green,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Ajout ou modification d'un objectif : type, cible et nombre visé.
class _GoalDialog extends ConsumerStatefulWidget {
  const _GoalDialog({required this.childKey, required this.initial});

  final ChildKey childKey;
  final Goal initial;

  @override
  ConsumerState<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends ConsumerState<_GoalDialog> {
  late String _type = widget.initial.type;
  late String _target = widget.initial.target;
  late int _count = widget.initial.count;

  /// Les cibles possibles du type choisi : (valeur enregistrée, texte).
  List<(String, String)> _targets() {
    switch (_type) {
      case goalTypeGame:
        return [
          for (final game in GameType.menuGames) (game.id, gameLabel(game.id)),
        ];
      case goalTypeCounting:
        return [
          for (final game in GameType.countingGames)
            (game.id, gameLabel(game.id)),
        ];
      case goalTypeLetters:
        return [
          for (final game in GameType.lettersGames)
            (game.id, gameLabel(game.id)),
        ];
      case goalTypeSequence:
        return const [];
      case goalTypeStory:
        final stories =
            ref.watch(_childStoriesProvider(widget.childKey)).value ?? [];
        final language = context.locale.languageCode;
        return [
          for (final story in stories)
            (story.progressName, story.titre(language)),
        ];
      default:
        final routines =
            ref.watch(childRoutinesProvider(widget.childKey)).value ?? [];
        return [for (final routine in routines) (routine.name, routine.name)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets();
    // Une cible qui n'existe plus (routine renommée...) reste choisie.
    final values = {for (final (value, _) in targets) value};
    final items = [
      DropdownMenuItem(value: '', child: Text('goals.any.$_type'.tr())),
      for (final (value, label) in targets)
        DropdownMenuItem(
          value: value,
          child: Text(label, overflow: TextOverflow.ellipsis),
        ),
      if (_target.isNotEmpty && !values.contains(_target))
        DropdownMenuItem(
          value: _target,
          child: Text(goalTargetLabel(_type, _target)),
        ),
    ];

    return AlertDialog(
      title: Text(
        widget.initial.id.isEmpty ? 'goals.add'.tr() : 'goals.edit'.tr(),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('goals.typeLabel'.tr()),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                for (final type in goalTypes)
                  ButtonSegment(
                    value: type,
                    icon: Icon(goalIcon(type)),
                    tooltip: 'goals.types.$type'.tr(),
                  ),
              ],
              selected: {_type},
              onSelectionChanged: (selection) => setState(() {
                _type = selection.first;
                _target = '';
              }),
            ),
            const SizedBox(height: 4),
            Text(
              'goals.types.$_type'.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _target,
              isExpanded: true,
              decoration: InputDecoration(labelText: 'goals.targetLabel'.tr()),
              items: items,
              onChanged: (value) => setState(() => _target = value ?? ''),
            ),
            const SizedBox(height: 16),
            Text('goals.countLabel'.tr()),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.outlined(
                  tooltip: 'goals.less'.tr(),
                  onPressed: _count > 1 ? () => setState(() => _count--) : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 56,
                  child: Text(
                    '$_count',
                    textAlign: TextAlign.center,
                    style: ParentTheme.display(24),
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'goals.more'.tr(),
                  onPressed: _count < 21
                      ? () => setState(() => _count++)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            widget.initial.copyWith(
              type: _type,
              target: _target,
              count: _count,
              // Changer le type ou la cible repart de zéro.
              done:
                  _type == widget.initial.type &&
                      _target == widget.initial.target
                  ? widget.initial.done
                  : 0,
            ),
          ),
          child: Text('goals.save'.tr()),
        ),
      ],
    );
  }
}

/// Ouvre l'écran « Objectifs de la semaine » de l'enfant [key].
Future<void> openGoals(BuildContext context, ChildKey key, String childName) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ParentSpace(
        child: GoalsScreen(childKey: key, childName: childName),
      ),
    ),
  );
}
