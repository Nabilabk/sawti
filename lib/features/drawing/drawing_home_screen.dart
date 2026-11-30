import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/models/drawing.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/drawing_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/sentence_words.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import 'coloring_pages.dart';
import 'drawing_elements.dart';
import 'drawing_prefs.dart';
import 'drawing_tools.dart';
import 'guided_drawings.dart';

/// L'idée du jour : celle choisie par le parent, sinon un pictogramme de
/// l'enfant qui change chaque jour. `null` sans pictogramme.
final drawingIdeaPictogramProvider = Provider<Pictogram?>((ref) {
  final pictograms = [
    for (final p in ref.watch(pictogramsProvider).value ?? const <Pictogram>[])
      if (p.category != sentenceCategoryLinks) p,
  ];
  if (pictograms.isEmpty) return null;
  final chosen = ref.watch(drawingIdeaProvider).value ?? '';
  for (final p in pictograms) {
    if (p.id == chosen) return p;
  }
  final now = DateTime.now();
  final day = now.difference(DateTime(now.year)).inDays;
  return pictograms[day % pictograms.length];
});

/// « Je dessine » sur l'accueil enfant, au style des autres espaces (la
/// gare de « Compter », les « Tableaux ») : reprendre le dessin pas fini,
/// dessiner librement, colorier, dessiner pas à pas, voir son frigo, et
/// l'idée du jour.
class DrawingHomeScreen extends ConsumerWidget {
  const DrawingHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    if (child == null) {
      return TrainPage(
        title: 'drawing.title'.tr(),
        child: ref.watch(childrenProvider).isLoading
            ? const LoadingView()
            : EmptyState(
                message: 'drawing.no_child'.tr(),
                icon: Icons.brush_rounded,
              ),
      );
    }
    final draft = ref.watch(drawingDraftProvider);
    final count =
        (ref.watch(drawingsProvider).value ?? const <Drawing>[]).length;
    final idea = ref.watch(drawingIdeaPictogramProvider);
    final arabic = context.locale.languageCode == 'ar';

    Widget iconTile(IconData icon, Color tint, Color accent) => Container(
      width: 92,
      height: 92,
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Icon(icon, size: 56, color: accent),
    );

    final cards = <Widget>[
      if (draft != null)
        _SpaceCard(
          title: 'drawing.continue_title'.tr(),
          subtitle: 'drawing.continue_text'.tr(),
          leading: Container(
            width: 92,
            height: 92,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: DrawingColors.violetLine, width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ExcludeSemantics(
                child: DrawingLayers(
                  elements: draft.elements,
                  size: const Size.square(88),
                  paper: draft.paper,
                ),
              ),
            ),
          ),
          onTap: () => context.go(AppRoutes.drawingResume),
        ),
      _SpaceCard(
        title: 'drawing.free'.tr(),
        subtitle: 'drawing.free_hint'.tr(),
        leading: iconTile(
          Icons.brush_rounded,
          const Color(0xFFFBE1EA),
          const Color(0xFFC8577E),
        ),
        onTap: () => context.go(AppRoutes.drawingFree),
      ),
      _SpaceCard(
        title: 'drawing.coloring'.tr(),
        subtitle: 'drawing.coloring_hint'.tr(),
        leading: iconTile(
          Icons.format_paint_rounded,
          const Color(0xFFDDF3DD),
          const Color(0xFF3E9A5A),
        ),
        onTap: () => context.go(AppRoutes.coloring),
      ),
      _SpaceCard(
        title: 'drawing.with_me'.tr(),
        subtitle: 'drawing.with_me_hint'.tr(),
        leading: iconTile(
          Icons.gesture_rounded,
          const Color(0xFFFFF1C9),
          TrainColors.amber,
        ),
        onTap: () => context.go(AppRoutes.guided),
      ),
      _SpaceCard(
        title: 'drawing.gallery'.tr(),
        subtitle: count == 0
            ? 'drawing.gallery_hint_empty'.tr()
            : 'drawing.gallery_hint'.tr(args: ['$count']),
        leading: iconTile(
          Icons.photo_library_rounded,
          const Color(0xFFDCEBFA),
          const Color(0xFF4A86C5),
        ),
        onTap: () => context.go(AppRoutes.drawingGallery),
      ),
      if (idea != null)
        _SpaceCard(
          title: 'drawing.idea_title'.tr(),
          subtitle: 'drawing.idea_text'.tr(
            args: [arabic ? idea.labelAr : idea.labelFr],
          ),
          leading: Container(
            width: 92,
            height: 92,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: TrainColors.violetPale,
              borderRadius: BorderRadius.circular(20),
            ),
            child: ExcludeSemantics(child: PictogramImage(idea.image)),
          ),
          onTap: () => context.go(AppRoutes.drawingIdea(idea.id)),
        ),
    ];

    return TrainPage(
      title: 'drawing.title'.tr(),
      bubble: 'drawing.welcome'.tr(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        children: [
          for (final card in cards) ...[card, const SizedBox(height: 16)],
        ],
      ),
    );
  }
}

/// Une carte blanche des espaces enfant : une image à gauche, un titre et
/// une ligne d'explication.
class _SpaceCard extends StatelessWidget {
  const _SpaceCard({
    required this.title,
    required this.subtitle,
    required this.leading,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final Widget leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: TrainColors.ink,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFF4E5B66),
                          ),
                        ),
                      ],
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

/// Choisir une page à colorier : les 10 pages en grandes miniatures.
class ColoringPickerScreen extends StatelessWidget {
  const ColoringPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Picker(
      title: 'drawing.coloring'.tr(),
      bubble: 'drawing.pick_page'.tr(),
      items: [
        for (final page in coloringPages)
          (
            'drawing.pages.${page.id}'.tr(),
            AppRoutes.coloringPage(page.id),
            ColoringThumbnailPainter(page) as CustomPainter,
          ),
      ],
    );
  }
}

/// Choisir un dessin à faire pas à pas.
class GuidedPickerScreen extends StatelessWidget {
  const GuidedPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _Picker(
      title: 'drawing.with_me'.tr(),
      bubble: 'drawing.pick_guided'.tr(),
      items: [
        for (final drawing in guidedDrawings)
          (
            'drawing.guided.${drawing.id}'.tr(),
            AppRoutes.guidedDrawing(drawing.id),
            GuidedThumbnailPainter(drawing) as CustomPainter,
          ),
      ],
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    required this.title,
    required this.bubble,
    required this.items,
  });

  final String title;
  final String bubble;
  final List<(String, String, CustomPainter)> items;

  @override
  Widget build(BuildContext context) {
    return TrainPage(
      title: title,
      bubble: bubble,
      onBack: () => context.go(AppRoutes.drawing),
      child: GridView.extent(
        maxCrossAxisExtent: 220,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.85,
        children: [
          for (final (label, route, painter) in items)
            Semantics(
              button: true,
              label: label,
              child: Card(
                color: Colors.white,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.go(route),
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: CustomPaint(painter: painter),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ExcludeSemantics(
                          child: Text(
                            label,
                            style: const TextStyle(
                              color: Colors.black87,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
