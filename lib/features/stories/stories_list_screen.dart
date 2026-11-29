import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/models/story.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/story_repository.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';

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

    return TrainPage(
      title: 'stories.title'.tr(),
      bubble: 'stories.welcome'.tr(),
      bubbleHint: 'stories.welcome_hint'.tr(),
      child: body,
    );
  }
}

class _StoriesGrid extends StatelessWidget {
  const _StoriesGrid({required this.stories});

  final List<Story> stories;

  /// Couleurs des cartes, l'une après l'autre (comme les gares).
  static const _tints = [
    Color(0xFFFFF1C9),
    Color(0xFFDDF3DD),
    Color(0xFFDCEBFA),
    Color(0xFFFBE1EA),
    TrainColors.violetPale,
  ];

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      // En bas : la place du nuage du coin calme.
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 300,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        mainAxisExtent: 270,
      ),
      itemCount: stories.length,
      itemBuilder: (context, index) {
        final story = stories[index];
        return _StoryCard(
          story: story,
          tint: _tints[index % _tints.length],
          onTap: () => context.go(AppRoutes.readStory(story.id)),
        );
      },
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({
    required this.story,
    required this.tint,
    required this.onTap,
  });

  final Story story;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return PopOnTap(
      scale: 1.03,
      child: Container(
        decoration: trainCard(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: story.cover.isEmpty
                          ? const Icon(
                              Icons.menu_book_rounded,
                              size: 80,
                              color: TrainColors.violet,
                            )
                          : PictogramImage(story.cover),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    story.titre(context.locale.languageCode),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: TrainColors.ink,
                      height: 1.15,
                    ),
                  ),
                  Text(
                    'stories.pages_count'.tr(
                      namedArgs: {'count': '${story.pages.length}'},
                    ),
                    style: textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF4E5B66),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
