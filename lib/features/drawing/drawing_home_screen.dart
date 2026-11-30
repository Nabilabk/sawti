import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/repositories/child_repository.dart';
import '../boards/train_page.dart';
import 'coloring_pages.dart';

/// « Je dessine » sur l'accueil enfant : dessiner librement, colorier une
/// page, ou regarder « Mes dessins ».
class DrawingHomeScreen extends ConsumerWidget {
  const DrawingHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(selectedChildProvider) == null) {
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
    final cards = [
      (
        'drawing.free'.tr(),
        Icons.brush_rounded,
        const Color(0xFFFBE1EA),
        const Color(0xFFC8577E),
        AppRoutes.drawingFree,
      ),
      (
        'drawing.coloring'.tr(),
        Icons.format_paint_rounded,
        const Color(0xFFDDF3DD),
        const Color(0xFF3E9A5A),
        AppRoutes.coloring,
      ),
      (
        'drawing.gallery'.tr(),
        Icons.photo_library_rounded,
        const Color(0xFFDCEBFA),
        const Color(0xFF4A86C5),
        AppRoutes.drawingGallery,
      ),
    ];
    final dark = Theme.of(context).brightness == Brightness.dark;
    return TrainPage(
      title: 'drawing.title'.tr(),
      bubble: 'drawing.welcome'.tr(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        children: [
          for (final (label, icon, tint, accent, route) in cards) ...[
            Card(
              color: dark ? null : tint,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context.go(route),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: dark
                            ? accent.withValues(alpha: 0.25)
                            : Colors.white,
                        child: Icon(icon, size: 44, color: accent),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Text(
                          label,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }
}

/// Choisir une page à colorier : les 10 pages en grandes miniatures.
class ColoringPickerScreen extends StatelessWidget {
  const ColoringPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return TrainPage(
      title: 'drawing.coloring'.tr(),
      bubble: 'drawing.pick_page'.tr(),
      child: GridView.extent(
        maxCrossAxisExtent: 220,
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.85,
        children: [
          for (final page in coloringPages)
            Semantics(
              button: true,
              label: 'drawing.pages.${page.id}'.tr(),
              child: Card(
                color: Colors.white,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => context.go(AppRoutes.coloringPage(page.id)),
                  child: Column(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: CustomPaint(
                              painter: ColoringThumbnailPainter(page),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ExcludeSemantics(
                          child: Text(
                            'drawing.pages.${page.id}'.tr(),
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
