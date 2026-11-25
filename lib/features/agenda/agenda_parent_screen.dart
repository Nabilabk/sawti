import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/agenda_event.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/story.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/event_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/story_repository.dart';

/// Côté parent : l'agenda de l'enfant actif (médecin, anniversaire,
/// sortie...). Ajouter, modifier, supprimer ; un événement peut être lié
/// à une histoire sociale. Un rappel est envoyé la veille à 18 h.
class AgendaParentScreen extends ConsumerWidget {
  const AgendaParentScreen({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    AgendaEvent? event,
  ) async {
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(eventRepositoryProvider);
    if (child == null || repository == null) return;
    final saved = await Navigator.of(context).push<AgendaEvent>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => EventEditorScreen(initial: event),
      ),
    );
    if (saved == null) return;
    try {
      await repository.saveEvent(child.id, saved);
    } catch (_) {
      if (context.mounted) _message(context, 'agenda.saveError'.tr());
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    AgendaEvent event,
  ) async {
    final language = context.locale.languageCode;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('agenda.deleteTitle'.tr(args: [event.title(language)])),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('common.delete'.tr()),
          ),
        ],
      ),
    );
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(eventRepositoryProvider);
    if (confirmed != true || child == null || repository == null) return;
    try {
      await repository.deleteEvent(child.id, event.id);
    } catch (_) {
      if (context.mounted) _message(context, 'agenda.saveError'.tr());
    }
  }

  void _message(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final events = ref.watch(eventsProvider);
    final locale = context.locale.toString();
    final language = context.locale.languageCode;
    final today = DateTime.now();
    final todayStart = DateTime(today.year, today.month, today.day);

    return Scaffold(
      appBar: AppBar(
        title: Text('agenda.parentTitle'.tr(args: [child?.firstName ?? ''])),
      ),
      floatingActionButton: child == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(context, ref, null),
              icon: const Icon(Icons.add),
              label: Text('agenda.add'.tr()),
            ),
      body: SafeArea(
        child: child == null
            ? Center(child: Text('progress.noChild'.tr()))
            : events.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(child: Text('agenda.loadError'.tr())),
                data: (all) {
                  final upcoming = [
                    for (final event in all)
                      if (!event.day.isBefore(todayStart)) event,
                  ];
                  final days = {
                    for (final event in upcoming) event.day,
                  }.toList()..sort();
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      Text(
                        'agenda.parentIntro'.tr(),
                        style: ParentTheme.body(
                          14,
                          color: ParentColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (upcoming.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'agenda.empty'.tr(),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      for (final day in days) ...[
                        Overline(DateFormat.MMMMEEEEd(locale).format(day)),
                        const SizedBox(height: 8),
                        for (final event in eventsOn(upcoming, day))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: ParentCard(
                              padding: EdgeInsets.zero,
                              onTap: () => _edit(context, ref, event),
                              child: ListTile(
                                leading: SizedBox.square(
                                  dimension: 48,
                                  child: event.pictogram.isEmpty
                                      ? const IconBadge(
                                          icon: Icons.event_outlined,
                                        )
                                      : PictogramImage(event.pictogram),
                                ),
                                title: Text(event.title(language)),
                                subtitle: Text(
                                  [
                                    event.time.isEmpty
                                        ? 'agenda.allDay'.tr()
                                        : event.time,
                                    if (event.storyId.isNotEmpty)
                                      'agenda.withStory'.tr(),
                                  ].join(' · '),
                                ),
                                trailing: IconButton(
                                  tooltip: 'common.delete'.tr(),
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _delete(context, ref, event),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}

/// Ajout ou modification d'un événement. Renvoie l'événement à
/// enregistrer, ou `null` si le parent annule.
class EventEditorScreen extends ConsumerStatefulWidget {
  const EventEditorScreen({super.key, this.initial});

  final AgendaEvent? initial;

  @override
  ConsumerState<EventEditorScreen> createState() => _EventEditorScreenState();
}

class _EventEditorScreenState extends ConsumerState<EventEditorScreen> {
  late final AgendaEvent? _initial = widget.initial;
  late DateTime _day =
      _initial?.day ??
      DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
  late String _time = _initial?.time ?? '';
  late String _pictogram = _initial?.pictogram ?? '';
  late String _storyId = _initial?.storyId ?? '';
  late final _titleFr = TextEditingController(text: _initial?.titleFr ?? '');
  late final _titleAr = TextEditingController(text: _initial?.titleAr ?? '');
  String? _error;

  @override
  void dispose() {
    _titleFr.dispose();
    _titleAr.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) setState(() => _day = picked);
  }

  Future<void> _pickTime() async {
    final current = AgendaEvent(
      id: '',
      day: _day,
      time: _time,
      titleFr: '',
      titleAr: '',
    ).hourMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: current?.hour ?? 10,
        minute: current?.minute ?? 0,
      ),
    );
    if (picked == null) return;
    setState(
      () => _time =
          '${picked.hour.toString().padLeft(2, '0')}:'
          '${picked.minute.toString().padLeft(2, '0')}',
    );
  }

  Future<void> _pickPictogram() async {
    final pictograms = ref.read(pictogramsProvider).value ?? const [];
    final image = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _PictogramSheet(pictograms: pictograms),
    );
    if (image != null) setState(() => _pictogram = image);
  }

  Future<void> _pickStory() async {
    final stories = ref.read(storiesProvider).value ?? const [];
    final id = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StorySheet(stories: stories, selected: _storyId),
    );
    if (id != null) setState(() => _storyId = id);
  }

  void _save() {
    if (_titleFr.text.trim().isEmpty && _titleAr.text.trim().isEmpty) {
      setState(() => _error = 'agenda.titleRequired'.tr());
      return;
    }
    Navigator.of(context).pop(
      AgendaEvent(
        id: _initial?.id ?? '',
        day: _day,
        time: _time,
        titleFr: _titleFr.text.trim(),
        titleAr: _titleAr.text.trim(),
        pictogram: _pictogram,
        storyId: _storyId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final language = context.locale.languageCode;
    final stories = ref.watch(storiesProvider).value ?? const <Story>[];
    Story? story;
    for (final s in stories) {
      if (s.id == _storyId) story = s;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          (_initial == null ? 'agenda.addTitle' : 'agenda.editTitle').tr(),
        ),
        actions: [
          TextButton(onPressed: _save, child: Text('agenda.save'.tr())),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ParentCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.calendar_today_outlined),
                    title: Text('agenda.day'.tr()),
                    subtitle: Text(DateFormat.yMMMMEEEEd(locale).format(_day)),
                    onTap: _pickDay,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    secondary: const Icon(Icons.schedule_outlined),
                    title: Text('agenda.allDay'.tr()),
                    value: _time.isEmpty,
                    onChanged: (allDay) =>
                        allDay ? setState(() => _time = '') : _pickTime(),
                  ),
                  if (_time.isNotEmpty)
                    ListTile(
                      leading: const SizedBox(width: 24),
                      title: Text('agenda.time'.tr()),
                      subtitle: Text(_time),
                      onTap: _pickTime,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleFr,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'agenda.titleFr'.tr(),
                hintText: 'agenda.titleFrHint'.tr(),
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleAr,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(
                labelText: 'agenda.titleAr'.tr(),
                hintText: 'agenda.titleArHint'.tr(),
              ),
            ),
            const SizedBox(height: 16),
            ParentCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: SizedBox.square(
                      dimension: 40,
                      child: _pictogram.isEmpty
                          ? const Icon(Icons.image_outlined)
                          : PictogramImage(_pictogram),
                    ),
                    title: Text('agenda.pictogram'.tr()),
                    subtitle: Text('agenda.pictogramHint'.tr()),
                    onTap: _pickPictogram,
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: Icon(
                      story == null
                          ? Icons.menu_book_outlined
                          : Icons.menu_book,
                    ),
                    title: Text('agenda.story'.tr()),
                    subtitle: Text(
                      story == null
                          ? 'agenda.noStory'.tr()
                          : story.titre(language),
                    ),
                    onTap: _pickStory,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les pictogrammes de l'enfant ; renvoie l'image touchée.
class _PictogramSheet extends StatelessWidget {
  const _PictogramSheet({required this.pictograms});

  final List<Pictogram> pictograms;

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'agenda.pictogram'.tr(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 120,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                itemCount: pictograms.length,
                itemBuilder: (context, index) {
                  final p = pictograms[index];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(p.image),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          children: [
                            Expanded(child: PictogramImage(p.image)),
                            const SizedBox(height: 4),
                            Text(
                              language == 'ar' ? p.labelAr : p.labelFr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
      ),
    );
  }
}

/// Les histoires de l'enfant ; renvoie l'id choisi (vide = aucune).
class _StorySheet extends StatelessWidget {
  const _StorySheet({required this.stories, required this.selected});

  final List<Story> stories;
  final String selected;

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ListTile(
              leading: const Icon(Icons.block),
              title: Text('agenda.noStory'.tr()),
              trailing: selected.isEmpty ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(''),
            ),
            for (final story in stories)
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(story.titre(language)),
                trailing: story.id == selected ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop(story.id),
              ),
          ],
        ),
      ),
    );
  }
}
