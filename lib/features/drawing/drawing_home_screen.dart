import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/models/drawing.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/drawing_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/sentence_words.dart';
import '../boards/train_page.dart';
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

/// « Je dessine » sur l'accueil enfant, « l'atelier » : reprendre le
/// dessin pas fini, dessiner librement, colorier, dessiner pas à pas, voir
/// son frigo, et l'idée du jour. Le bouton « Calme » réduit les couleurs.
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
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final draft = ref.watch(drawingDraftProvider);
    final calm = ref.watch(drawingCalmProvider);
    final count =
        (ref.watch(drawingsProvider).value ?? const <Drawing>[]).length;
    final idea = ref.watch(drawingIdeaPictogramProvider);
    final arabic = context.locale.languageCode == 'ar';

    final cards = [
      (
        'drawing.free'.tr(),
        Icons.brush_rounded,
        const Color(0xFFFBE1EA),
        const Color(0xFFC8577E),
        AppRoutes.drawingFree,
        null,
      ),
      (
        'drawing.coloring'.tr(),
        Icons.format_paint_rounded,
        const Color(0xFFDDF3DD),
        const Color(0xFF3E9A5A),
        AppRoutes.coloring,
        null,
      ),
      (
        'drawing.with_me'.tr(),
        Icons.gesture_rounded,
        const Color(0xFFFFF1C9),
        const Color(0xFFB07A00),
        AppRoutes.guided,
        'drawing.new_badge'.tr(),
      ),
      (
        'drawing.gallery'.tr(),
        Icons.photo_library_rounded,
        const Color(0xFFDCEBFA),
        const Color(0xFF4A86C5),
        AppRoutes.drawingGallery,
        count > 0 ? '$count' : null,
      ),
    ];

    return Scaffold(
      backgroundColor: dark ? null : DrawingColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Row(
                  children: [
                    RoundToolButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'drawing.back_home'.tr(),
                      onPressed: () => context.go(AppRoutes.home),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'drawing.title'.tr(),
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                    FilterChip(
                      avatar: const Icon(Icons.bedtime_outlined, size: 20),
                      label: Text('drawing.calm'.tr()),
                      tooltip: 'drawing.calm_hint'.tr(),
                      labelStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      selected: calm,
                      onSelected: (_) =>
                          ref.read(drawingCalmProvider.notifier).toggle(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFB9A3E8),
                        shape: BoxShape.circle,
                      ),
                      child: ChildAvatar(
                        firstName: child.firstName,
                        photo: child.photo,
                        avatar: child.avatar,
                        radius: 30,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: const BorderRadiusDirectional.only(
                            topStart: Radius.circular(20),
                            topEnd: Radius.circular(20),
                            bottomEnd: Radius.circular(20),
                            bottomStart: Radius.circular(6),
                          ),
                        ),
                        child: Text(
                          'drawing.welcome'.tr(),
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (draft != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: DrawingColors.violetLine,
                                width: 2,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: ExcludeSemantics(
                                child: DrawingLayers(
                                  elements: draft.elements,
                                  size: const Size.square(80),
                                  paper: draft.paper,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'drawing.continue_title'.tr(),
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  'drawing.continue_text'.tr(),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FilledButton.icon(
                                  onPressed: () =>
                                      context.go(AppRoutes.drawingResume),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: DrawingColors.violet,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 44),
                                  ),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: Text('drawing.continue'.tr()),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.05,
                  children: [
                    for (final (label, icon, tint, accent, route, badge)
                        in cards)
                      Card(
                        color: dark ? null : tint,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                        child: InkWell(
                          onTap: () => context.go(route),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CircleAvatar(
                                      radius: 32,
                                      backgroundColor: dark
                                          ? accent.withValues(alpha: 0.25)
                                          : Colors.white,
                                      child: Icon(
                                        icon,
                                        size: 34,
                                        color: accent,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (badge != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          badge,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: DrawingColors.ink,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: dark
                                          ? scheme.onSurface
                                          : DrawingColors.ink,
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
                if (idea != null) ...[
                  const SizedBox(height: 16),
                  Material(
                    color: dark ? scheme.surface : DrawingColors.violetPale,
                    borderRadius: BorderRadius.circular(22),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () => context.go(AppRoutes.drawingIdea(idea.id)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ExcludeSemantics(
                                child: PictogramImage(idea.image),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'drawing.idea_title'.tr(),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: dark
                                          ? scheme.onSurfaceVariant
                                          : DrawingColors.violetDark,
                                    ),
                                  ),
                                  Text(
                                    'drawing.idea_text'.tr(
                                      args: [
                                        arabic ? idea.labelAr : idea.labelFr,
                                      ],
                                    ),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, size: 32),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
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
