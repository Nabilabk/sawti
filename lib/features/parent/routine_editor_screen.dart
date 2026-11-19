import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../core/pictogram_image.dart';
import '../../core/reminder_service.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/models/story.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/repositories/story_repository.dart';
import '../stories/parent/stories_manage_screen.dart';

/// Création ou modification d'une routine de l'enfant actif : nom,
/// moment, étapes choisies parmi ses pictogrammes, durée de chaque étape.
/// Les étapes se réordonnent par glisser-déposer.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({super.key, this.routine});

  /// La routine à modifier, ou `null` pour en créer une.
  final Routine? routine;

  /// Durée d'une nouvelle étape, et bornes de la durée, en minutes.
  static const int defaultMinutes = 5;
  static const int minMinutes = 1;
  static const int maxMinutes = 60;

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

/// Une étape en cours de modification. [key] reste la même quand l'étape
/// change de place, même si le même pictogramme apparaît deux fois.
class _EditableStep {
  _EditableStep(this.key, this.pictogramId, this.minutes, this.storyId);

  final Key key;
  final String pictogramId;
  int minutes;

  /// Histoire à lire avant l'étape, ou vide.
  String storyId;
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.routine?.name);
  late String _moment = widget.routine?.moment ?? routineMoments.keys.first;
  late final List<_EditableStep> _steps = [
    for (final step in widget.routine?.steps ?? const <RoutineStep>[])
      _newStep(step.pictogramId, step.durationMinutes, step.storyId),
  ];
  int _nextKey = 0;
  bool _loading = false;

  /// Heure du rappel (`HH:mm`), ou `null` pour aucun rappel.
  late String? _reminder = widget.routine?.reminder;

  Future<void> _pickReminder() async {
    final current = ReminderService.parseTime(_reminder);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: current?.hour ?? 7,
        minute: current?.minute ?? 30,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _reminder = ReminderService.formatTime(picked.hour, picked.minute);
    });
    final allowed = await ReminderService.instance.requestPermission();
    if (!allowed && mounted) _showMessage('reminders.permissionDenied'.tr());
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  _EditableStep _newStep(
    String pictogramId,
    int minutes, [
    String storyId = '',
  ]) {
    return _EditableStep(ValueKey(_nextKey++), pictogramId, minutes, storyId);
  }

  /// Choix de l'histoire à lire avant l'étape (« Aucune histoire » pour
  /// retirer le lien).
  Future<void> _chooseStory(_EditableStep step, List<Story> stories) async {
    final storyId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          _StoryPicker(stories: stories, selected: step.storyId),
    );
    if (storyId == null || !mounted) return;
    setState(() => step.storyId = storyId);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() => _steps.insert(newIndex, _steps.removeAt(oldIndex)));
  }

  void _changeMinutes(_EditableStep step, int delta) {
    setState(() {
      step.minutes = (step.minutes + delta).clamp(
        RoutineEditorScreen.minMinutes,
        RoutineEditorScreen.maxMinutes,
      );
    });
  }

  Future<void> _addStep(List<Pictogram> pictograms) async {
    final pictogramId = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PictogramPicker(pictograms: pictograms),
    );
    if (pictogramId == null) return;
    setState(() {
      _steps.add(_newStep(pictogramId, RoutineEditorScreen.defaultMinutes));
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_steps.isEmpty) {
      _showMessage('parent.addStepRequired'.tr());
      return;
    }
    final repository = ref.read(routineRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;

    setState(() => _loading = true);
    try {
      await repository.saveRoutine(
        child.id,
        Routine(
          id: widget.routine?.id ?? '',
          name: _name.text.trim(),
          moment: _moment,
          steps: [
            for (final step in _steps)
              RoutineStep(
                pictogramId: step.pictogramId,
                durationMinutes: step.minutes,
                storyId: step.storyId,
              ),
          ],
          reminder: _reminder,
        ),
      );
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) _showMessage('parent.saveRoutineError'.tr());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pictograms = ref.watch(pictogramsProvider).value ?? const [];
    final byId = {for (final pictogram in pictograms) pictogram.id: pictogram};
    final stories = ref.watch(storiesProvider).value ?? const <Story>[];
    final storiesById = {for (final story in stories) story.id: story};
    final textTheme = Theme.of(context).textTheme;
    final totalMinutes = _steps.fold(0, (total, step) => total + step.minutes);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.routine == null
              ? 'parent.createRoutine'.tr()
              : 'parent.editRoutine'.tr(),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ReorderableListView(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            onReorderItem: _reorder,
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: InputDecoration(
                    labelText: 'parent.routineName'.tr(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  validator: (value) => (value?.trim() ?? '').isEmpty
                      ? 'parent.routineNameRequired'.tr()
                      : null,
                ),
                const SizedBox(height: 24),
                Text('parent.moment'.tr(), style: textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final moment in routineMoments.entries)
                      ChoiceChip(
                        label: Text(
                          context.locale.languageCode == 'ar'
                              ? {
                                  'matin': 'الصباح',
                                  'apres-midi': 'بعد الظهر',
                                  'soir': 'المساء',
                                }[moment.key]!
                              : moment.value,
                        ),
                        selected: _moment == moment.key,
                        onSelected: (_) => setState(() => _moment = moment.key),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.alarm),
                    title: Text('reminders.field'.tr()),
                    subtitle: Text(
                      _reminder == null
                          ? 'reminders.none'.tr()
                          : 'reminders.everyDayAt'.tr(args: [_reminder!]),
                    ),
                    onTap: _pickReminder,
                    trailing: _reminder == null
                        ? const Icon(Icons.add_alarm)
                        : IconButton(
                            tooltip: 'reminders.clear'.tr(),
                            icon: const Icon(Icons.alarm_off),
                            onPressed: () => setState(() => _reminder = null),
                          ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  '${'parent.steps'.tr()} · $totalMinutes ${'parent.minutes'.tr()}',
                  style: textTheme.titleSmall,
                ),
                if (_steps.length > 1) Text('parent.reorderSteps'.tr()),
                const SizedBox(height: 8),
              ],
            ),
            footer: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _loading || pictograms.isEmpty
                        ? null
                        : () => _addStep(pictograms),
                    icon: const Icon(Icons.add),
                    label: Text('parent.addStep'.tr()),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : Text('parent.saveRoutine'.tr()),
                  ),
                ],
              ),
            ),
            children: [
              for (final (index, step) in _steps.indexed)
                _StepCard(
                  key: step.key,
                  index: index,
                  pictogram: byId[step.pictogramId],
                  minutes: step.minutes,
                  onLess: () => _changeMinutes(step, -1),
                  onMore: () => _changeMinutes(step, 1),
                  onRemove: () => setState(() => _steps.remove(step)),
                  story: storiesById[step.storyId],
                  onChooseStory: () => _chooseStory(step, stories),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    super.key,
    required this.index,
    required this.pictogram,
    required this.minutes,
    required this.onLess,
    required this.onMore,
    required this.onRemove,
    required this.story,
    required this.onChooseStory,
  });

  final int index;

  /// L'histoire liée à l'étape, ou `null`.
  final Story? story;
  final VoidCallback onChooseStory;

  /// `null` si le pictogramme a été retiré du tableau de l'enfant.
  final Pictogram? pictogram;
  final int minutes;
  final VoidCallback onLess;
  final VoidCallback onMore;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final pictogram = this.pictogram;
    final story = this.story;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.drag_handle),
              ),
            ),
            SizedBox.square(
              dimension: 56,
              child: pictogram == null
                  ? const Icon(Icons.image_not_supported_outlined)
                  : PictogramImage(pictogram.image),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pictogram == null
                        ? 'parent.removedPictogram'.tr()
                        : context.locale.languageCode == 'ar'
                        ? pictogram.labelAr
                        : pictogram.labelFr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'parent.lessTime'.tr(),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline),
                        onPressed: minutes > RoutineEditorScreen.minMinutes
                            ? onLess
                            : null,
                      ),
                      Text('$minutes ${'parent.minutes'.tr()}'),
                      IconButton(
                        tooltip: 'parent.moreTime'.tr(),
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline),
                        onPressed: minutes < RoutineEditorScreen.maxMinutes
                            ? onMore
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: story == null
                  ? 'stories.routine.choose_story'.tr()
                  : '${'stories.routine.linked_story'.tr()} : '
                        '${story.titre(context.locale.languageCode)}',
              icon: Icon(
                story == null ? Icons.menu_book_outlined : Icons.menu_book,
                color: story == null
                    ? null
                    : Theme.of(context).colorScheme.primary,
              ),
              onPressed: onChooseStory,
            ),
            IconButton(
              tooltip: 'parent.removeStep'.tr(),
              icon: const Icon(Icons.delete_outline),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}

/// Grille des pictogrammes de l'enfant, pour choisir une étape.
/// Renvoie l'id du pictogramme touché.
class _PictogramPicker extends StatelessWidget {
  const _PictogramPicker({required this.pictograms});

  final List<Pictogram> pictograms;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Text(
            'parent.chooseStep'.tr(),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.85,
              ),
              itemCount: pictograms.length,
              itemBuilder: (context, index) {
                final pictogram = pictograms[index];
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(pictogram.id),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Expanded(child: PictogramImage(pictogram.image)),
                          const SizedBox(height: 4),
                          Text(
                            context.locale.languageCode == 'ar'
                                ? pictogram.labelAr
                                : pictogram.labelFr,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste des histoires de l'enfant, pour en lier une à une étape.
/// Renvoie l'id choisi (vide pour « Aucune histoire »).
class _StoryPicker extends StatelessWidget {
  const _StoryPicker({required this.stories, required this.selected});

  final List<Story> stories;
  final String selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              'stories.routine.choose_story'.tr(),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.block),
                title: Text('stories.routine.no_story'.tr()),
                trailing: selected.isEmpty ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop(''),
              ),
            ),
            if (stories.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'stories.parent.empty'.tr(),
                  textAlign: TextAlign.center,
                ),
              ),
            for (final story in stories)
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(8),
                  leading: StoryThumbnail(image: story.cover, size: 48),
                  title: Text(story.titre(context.locale.languageCode)),
                  trailing: story.id == selected
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.of(context).pop(story.id),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
