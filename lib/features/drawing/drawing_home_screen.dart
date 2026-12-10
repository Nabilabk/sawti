import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/models/drawing.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/drawing_repository.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import 'coloring_pages.dart';
import 'drawing_elements.dart';
import 'drawing_prefs.dart';
import 'drawing_tools.dart';
import 'guided_drawings.dart';

/// L'idée du jour : un des 10 sujets faciles à dessiner (ceux des pages à
/// colorier : maison, chat, soleil…), choisi par le parent, sinon un
/// nouveau chaque jour.
final drawingIdeaPageProvider = Provider<ColoringPage>((ref) {
  final chosen = ref.watch(drawingIdeaProvider).value ?? '';
  final page = coloringPageById(chosen);
  if (page != null) return page;
  final now = DateTime.now();
  final day = now.difference(DateTime(now.year)).inDays;
  return coloringPages[day % coloringPages.length];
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
    // Les dessins sur le frigo (pas ceux que l'enfant a enlevés).
    final count = (ref.watch(drawingsProvider).value ?? const <Drawing>[])
        .where((d) => !d.offFridge)
        .length;
    final idea = ref.watch(drawingIdeaPageProvider);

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
      _SpaceCard(
        title: 'drawing.idea_title'.tr(),
        subtitle: 'drawing.idea_text'.tr(
          args: ['drawing.ideas.${idea.id}'.tr()],
        ),
        leading: Container(
          width: 92,
          height: 92,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: TrainColors.violetPale,
            borderRadius: BorderRadius.circular(20),
          ),
          child: ExcludeSemantics(
            child: CustomPaint(painter: ColoringThumbnailPainter(idea)),
          ),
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

/// Choisir une page à colorier : « Continue ton coloriage » en haut, des
/// filtres par thème (avec une image) et les pages en grandes miniatures,
/// avec une étoile si l'enfant l'a déjà finie ou « En cours ».
class ColoringPickerScreen extends ConsumerStatefulWidget {
  const ColoringPickerScreen({super.key});

  @override
  ConsumerState<ColoringPickerScreen> createState() =>
      _ColoringPickerScreenState();
}

class _ColoringPickerScreenState extends ConsumerState<ColoringPickerScreen> {
  /// Le thème choisi (`null` : tout).
  ColoringTheme? _theme;

  static const _themes = <(ColoringTheme?, IconData, String)>[
    (null, Icons.apps_rounded, 'all'),
    (ColoringTheme.animals, Icons.pets_rounded, 'animals'),
    (ColoringTheme.home, Icons.home_rounded, 'home'),
    (ColoringTheme.nature, Icons.local_florist_rounded, 'nature'),
  ];

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(coloringDraftProvider);
    final draftPage = draft == null ? null : coloringPageById(draft.page);
    final finished = {
      for (final d in ref.watch(drawingsProvider).value ?? const <Drawing>[])
        if (d.isColoring) d.page,
    };
    final pages = [
      for (final page in coloringPages)
        if (_theme == null || page.theme == _theme) page,
    ];

    return TrainPage(
      title: 'drawing.coloring'.tr(),
      bubble: 'drawing.pick_page'.tr(),
      onBack: () => context.go(AppRoutes.drawing),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            sliver: SliverList.list(
              children: [
                if (draft != null && draftPage != null) ...[
                  _SpaceCard(
                    title: 'drawing.continue_coloring'.tr(),
                    subtitle: 'drawing.pages.${draftPage.id}'.tr(),
                    leading: Container(
                      width: 92,
                      height: 92,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: DrawingColors.violetLine,
                          width: 2,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.memory(
                          draft.png,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    onTap: () =>
                        context.go(AppRoutes.coloringPage(draftPage.id)),
                  ),
                  const SizedBox(height: 16),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (theme, icon, key) in _themes)
                      _ThemeChip(
                        icon: icon,
                        label: 'drawing.themes.$key'.tr(),
                        selected: _theme == theme,
                        onTap: () => setState(() => _theme = theme),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
            sliver: SliverGrid.extent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              childAspectRatio: 0.85,
              children: [
                for (final page in pages)
                  _PageCard(
                    page: page,
                    started: draftPage?.id == page.id,
                    done: finished.contains(page.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Un filtre du choix des pages : une image et un mot.
class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : TrainColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? DrawingColors.violet : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? DrawingColors.violet : const Color(0xFFEDE6DA),
            width: 2,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: SizedBox(
              height: 48,
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 24, color: foreground),
                    const SizedBox(width: 6),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: foreground,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Une page à colorier : sa miniature, son nom, et « Fini » (étoile) ou
/// « En cours ».
class _PageCard extends StatelessWidget {
  const _PageCard({
    required this.page,
    required this.started,
    required this.done,
  });

  final ColoringPage page;
  final bool started;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final name = 'drawing.pages.${page.id}'.tr();
    final status = started
        ? 'drawing.page_started'.tr()
        : done
        ? 'drawing.page_done'.tr()
        : null;
    return Semantics(
      button: true,
      label: status == null ? name : '$name, $status',
      child: Card(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(AppRoutes.coloringPage(page.id)),
          child: ExcludeSemantics(
            child: Stack(
              children: [
                Column(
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
                      child: Text(
                        name,
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                if (started)
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: DrawingColors.violetPale,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'drawing.page_started'.tr(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: DrawingColors.violetDark,
                        ),
                      ),
                    ),
                  )
                else if (done)
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF1C9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.star_rounded,
                        size: 24,
                        color: DrawingColors.star,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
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
