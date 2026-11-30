import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/parent_theme.dart';
import '../../../app/router.dart';
import '../../../core/pictogram_image.dart';
import '../../../data/models/story.dart';
import '../../../data/repositories/child_repository.dart';
import '../../../data/repositories/story_repository.dart';
import '../../../data/seed/stories.dart';
import '../../library/share_template_dialog.dart';
import '../../parent/space/parent_space_widgets.dart';

/// Espace parent, « Histoires » : les histoires de l'enfant actif, avec
/// les boutons pour en créer une ou ajouter une histoire modèle.
class StoriesManageScreen extends ConsumerWidget {
  const StoriesManageScreen({super.key});

  static void _message(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Story story) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'stories.parent.delete_title'.tr(
            args: [story.titre(context.locale.languageCode)],
          ),
        ),
        content: Text('stories.parent.delete_confirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('stories.parent.delete'.tr()),
          ),
        ],
      ),
    );
    final repository = ref.read(storyRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (confirmed != true || repository == null || child == null) return;
    try {
      await repository.deleteStory(child.id, story.id);
    } catch (_) {
      if (context.mounted) {
        _message(context, 'stories.parent.delete_error'.tr());
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final stories = ref.watch(storiesProvider);
    final count = stories.value?.length ?? 0;

    return Scaffold(
      appBar: AppBar(),
      body: ParentPage(
        children: [
          PageHeader(
            title: 'stories.parent.title'.tr(),
            subtitle: child == null
                ? null
                : 'stories.parent.count'.tr(args: [child.firstName, '$count']),
          ),
          const SizedBox(height: 16),
          if (child == null)
            _Empty('stories.parent.no_child'.tr())
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => context.push(AppRoutes.editStory),
                  icon: const Icon(Icons.add, size: 20),
                  label: Text('stories.parent.new'.tr()),
                ),
                OutlinedButton.icon(
                  onPressed: () => showStoryTemplates(context),
                  icon: const Icon(Icons.auto_stories_outlined, size: 20),
                  label: Text('stories.parent.template'.tr()),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...stories.when(
              loading: () => const [
                Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
              error: (_, _) => [_Empty('stories.parent.load_error'.tr())],
              data: (list) => list.isEmpty
                  ? [_Empty('stories.parent.empty'.tr())]
                  : [
                      for (final story in list) ...[
                        _StoryCard(
                          story: story,
                          onRead: () =>
                              context.push(AppRoutes.readStory(story.id)),
                          onEdit: () =>
                              context.push(AppRoutes.editStory, extra: story),
                          onDelete: () => _delete(context, ref, story),
                          onShare: () =>
                              shareStoryAsTemplate(context, ref, story),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
            ),
          ],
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

/// Petite image de page, sur le fond des pictogrammes.
class StoryThumbnail extends StatelessWidget {
  const StoryThumbnail({super.key, required this.image, this.size = 64});

  final String image;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ParentColors.pictoBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: image.isEmpty
          ? const Icon(Icons.menu_book_outlined, color: ParentColors.textMuted)
          : PictogramImage(image),
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({
    required this.story,
    required this.onRead,
    required this.onEdit,
    required this.onDelete,
    required this.onShare,
  });

  final Story story;
  final VoidCallback onRead;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StoryThumbnail(image: story.cover),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      story.titre(context.locale.languageCode),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.body(16, weight: FontWeight.w600),
                    ),
                    Text(
                      'stories.pages_count'.tr(
                        namedArgs: {'count': '${story.pages.length}'},
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final page in story.pages.skip(1))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: StoryThumbnail(image: page.image, size: 44),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(),
          Row(
            children: [
              TextButton.icon(
                onPressed: onRead,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('stories.parent.read'.tr()),
              ),
              const Spacer(),
              OutlinedButton(
                onPressed: onEdit,
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                child: Text('common.edit'.tr()),
              ),
              const SizedBox(width: 4),
              PopupMenuButton<String>(
                tooltip: 'space.more'.tr(),
                icon: const Icon(Icons.more_vert),
                onSelected: (value) =>
                    value == 'share' ? onShare() : onDelete(),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'share',
                    child: Text('library.share.action'.tr()),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      'stories.parent.delete'.tr(),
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
}

/// Feuille « Ajouter une histoire modèle » : un appui ajoute le modèle à
/// l'enfant actif (dans la langue du parent). Il reste modifiable.
Future<void> showStoryTemplates(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const _TemplatesSheet(),
  );
}

class _TemplatesSheet extends ConsumerStatefulWidget {
  const _TemplatesSheet();

  @override
  ConsumerState<_TemplatesSheet> createState() => _TemplatesSheetState();
}

class _TemplatesSheetState extends ConsumerState<_TemplatesSheet> {
  /// Le modèle en cours d'ajout.
  String? _adding;

  Future<void> _add(StoryTemplate template) async {
    final repository = ref.read(storyRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    final language = context.locale.languageCode;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _adding = template.id);
    try {
      await repository.saveStory(child.id, template.toStory());
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'stories.parent.template_added'.tr(
                args: [template.titre(language)],
              ),
            ),
          ),
        );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text('stories.parent.add_error'.tr())),
      );
    } finally {
      if (mounted) setState(() => _adding = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    final added = {
      for (final story in ref.watch(storiesProvider).value ?? const <Story>[])
        story.modeleId,
    };

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Text(
              'stories.parent.templates_title'.tr(),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'stories.parent.templates_hint'.tr(),
              style: ParentTheme.body(13, color: ParentColors.textMuted),
            ),
            const SizedBox(height: 12),
            for (final template in storyTemplates)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(8),
                  leading: StoryThumbnail(image: template.pages.first.image),
                  title: Text(template.titre(language)),
                  subtitle: Text(
                    added.contains(template.id)
                        ? 'stories.parent.already_added'.tr()
                        : 'stories.pages_count'.tr(
                            namedArgs: {'count': '${template.pages.length}'},
                          ),
                  ),
                  trailing: _adding == template.id
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : Icon(
                          added.contains(template.id)
                              ? Icons.check_circle
                              : Icons.add_circle_outline,
                          color: added.contains(template.id)
                              ? ParentColors.green
                              : null,
                        ),
                  onTap: _adding == null ? () => _add(template) : null,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
