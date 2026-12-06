import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/story.dart';
import '../../../data/repositories/child_repository.dart';
import '../../../data/repositories/story_repository.dart';
import '../../help/help_button.dart';
import '../../help/help_topics.dart';
import 'stories_manage_screen.dart';
import 'story_page_editor.dart';

/// Création ou modification d'une histoire de l'enfant actif : titre et
/// pages, réordonnables par glisser-déposer.
class StoryEditorScreen extends ConsumerStatefulWidget {
  const StoryEditorScreen({super.key, this.story});

  /// L'histoire à modifier, ou `null` pour en créer une.
  final Story? story;

  @override
  ConsumerState<StoryEditorScreen> createState() => _StoryEditorScreenState();
}

/// Une page en cours de modification. [key] reste la même quand la page
/// change de place.
class _EditablePage {
  _EditablePage(this.key, this.page);

  final Key key;
  StoryPage page;
}

class _StoryEditorScreenState extends ConsumerState<StoryEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _titreFr = TextEditingController(text: widget.story?.titreFr);
  late final _titreAr = TextEditingController(text: widget.story?.titreAr);
  late final List<_EditablePage> _pages = [
    for (final page in widget.story?.pages ?? const <StoryPage>[])
      _newPage(page),
  ];
  int _nextKey = 0;
  bool _loading = false;

  _EditablePage _newPage(StoryPage page) =>
      _EditablePage(ValueKey(_nextKey++), page);

  @override
  void dispose() {
    _titreFr.dispose();
    _titreAr.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _required(String? value) => (value?.trim() ?? '').isEmpty
      ? 'stories.editor.title_required'.tr()
      : null;

  void _reorder(int oldIndex, int newIndex) {
    setState(() => _pages.insert(newIndex, _pages.removeAt(oldIndex)));
  }

  Future<void> _addPage() async {
    final page = await editStoryPage(context);
    if (page == null || !mounted) return;
    setState(() => _pages.add(_newPage(page)));
  }

  Future<void> _editPage(_EditablePage editable) async {
    final page = await editStoryPage(context, page: editable.page);
    if (page == null || !mounted) return;
    setState(() => editable.page = page);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_pages.isEmpty) {
      _showMessage('stories.editor.page_required'.tr());
      return;
    }
    final repository = ref.read(storyRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;

    final story = Story(
      id: widget.story?.id ?? '',
      titreFr: _titreFr.text.trim(),
      titreAr: _titreAr.text.trim(),
      pages: [for (final editable in _pages) editable.page],
      creeLe: widget.story?.creeLe ?? DateTime.now(),
      modeleId: widget.story?.modeleId ?? '',
    );

    setState(() => _loading = true);
    try {
      await repository.saveStory(child.id, story);
      if (mounted) context.pop();
    } on StoryTooLargeException {
      if (mounted) _showMessage('stories.editor.too_large'.tr());
    } catch (_) {
      if (mounted) _showMessage('stories.editor.save_error'.tr());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.story == null
              ? 'stories.editor.create_title'.tr()
              : 'stories.editor.edit_title'.tr(),
        ),
        actions: const [HelpButton(topic: HelpTopic.story)],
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
                  controller: _titreFr,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'stories.editor.title_fr'.tr(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  validator: _required,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _titreAr,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: 'stories.editor.title_ar'.tr(),
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 24),
                Text(
                  '${'stories.editor.pages'.tr()} · ${_pages.length}',
                  style: textTheme.titleSmall,
                ),
                if (_pages.length > 1) Text('stories.editor.reorder_hint'.tr()),
                const SizedBox(height: 8),
              ],
            ),
            footer: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _loading ? null : _addPage,
                    icon: const Icon(Icons.add),
                    label: Text('stories.editor.add_page'.tr()),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 3),
                          )
                        : Text('stories.editor.save'.tr()),
                  ),
                ],
              ),
            ),
            children: [
              for (final (index, editable) in _pages.indexed)
                _PageCard(
                  key: editable.key,
                  index: index,
                  page: editable.page,
                  onEdit: () => _editPage(editable),
                  onRemove: () => setState(() => _pages.remove(editable)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageCard extends StatelessWidget {
  const _PageCard({
    super.key,
    required this.index,
    required this.page,
    required this.onEdit,
    required this.onRemove,
  });

  final int index;
  final StoryPage page;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final arabic = context.locale.languageCode == 'ar';
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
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
              StoryThumbnail(image: page.image),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'stories.editor.page_number'.tr(args: ['${index + 1}']),
                      style: textTheme.labelMedium,
                    ),
                    Text(
                      arabic ? page.texteAr : page.texteFr,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (page.hasVoice)
                      Row(
                        children: [
                          const Icon(Icons.mic, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            'stories.editor.has_voice'.tr(),
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'stories.editor.edit_page'.tr(),
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
              IconButton(
                tooltip: 'stories.editor.remove_page'.tr(),
                icon: const Icon(Icons.delete_outline),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
