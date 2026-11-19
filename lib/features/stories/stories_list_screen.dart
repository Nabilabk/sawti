import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/models/story.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/story_repository.dart';

/// Les histoires de l'enfant : une grande carte par histoire, avec pour
/// couverture l'image de la première page.
class StoriesListScreen extends ConsumerWidget {
  const StoriesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(storiesProvider);
    final children = ref.watch(childrenProvider);

    Widget body;
    if (ref.watch(selectedChildProvider) == null) {
      body = children.isLoading
          ? const LoadingView()
          : EmptyState(
              message: 'stories.no_child'.tr(),
              icon: Icons.menu_book_rounded,
            );
    } else {
      body = stories.when(
        loading: () => const LoadingView(),
        error: (error, stack) => EmptyState(
          message: 'stories.load_error'.tr(),
          icon: Icons.menu_book_rounded,
        ),
        data: (list) => list.isEmpty
            ? EmptyState(
                message: 'stories.empty'.tr(),
                icon: Icons.menu_book_rounded,
              )
            : _StoriesGrid(stories: list),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('stories.title'.tr())),
      body: SafeArea(child: body),
    );
  }
}

class _StoriesGrid extends StatelessWidget {
  const _StoriesGrid({required this.stories});

  final List<Story> stories;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 4
            : constraints.maxWidth >= 500
            ? 2
            : 1;
        return GridView.count(
          padding: const EdgeInsets.all(24),
          crossAxisCount: columns,
          mainAxisSpacing: 24,
          crossAxisSpacing: 24,
          childAspectRatio: columns == 1 ? 1.25 : 0.85,
          children: [
            for (final story in stories)
              _StoryCard(
                story: story,
                onTap: () => context.go(AppRoutes.readStory(story.id)),
              ),
          ],
        );
      },
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story, required this.onTap});

  final Story story;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                  ),
                  child: story.cover.isEmpty
                      ? const Icon(
                          Icons.menu_book_rounded,
                          size: 96,
                          color: AppTheme.primary,
                        )
                      : PictogramImage(story.cover),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                story.titre(context.locale.languageCode),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'stories.pages_count'.tr(
                  namedArgs: {'count': '${story.pages.length}'},
                ),
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
