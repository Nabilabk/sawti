import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../data/models/drawing.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/drawing_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../boards/train_page.dart';
import '../parent/space/parent_space_widgets.dart';

/// « Mes dessins », côté enfant : ses dessins en grand, un appui les
/// montre en plein écran. L'enfant ne peut rien supprimer.
class ChildGalleryScreen extends ConsumerWidget {
  const ChildGalleryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drawings = ref.watch(drawingsProvider).value ?? const <Drawing>[];
    return TrainPage(
      title: 'drawing.gallery'.tr(),
      child: drawings.isEmpty
          ? EmptyState(
              message: 'drawing.gallery_empty'.tr(),
              icon: Icons.photo_library_rounded,
            )
          : GridView.extent(
              maxCrossAxisExtent: 240,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
              mainAxisSpacing: 16,
              crossAxisSpacing: 16,
              children: [
                for (final (i, drawing) in drawings.indexed)
                  _Thumb(
                    drawing: drawing,
                    label: 'drawing.drawing_number'.tr(
                      args: ['${drawings.length - i}'],
                    ),
                    onTap: () => _openViewer(context, drawing),
                  ),
              ],
            ),
    );
  }
}

/// La galerie côté parent (ou thérapeute, en lecture seule) : chaque
/// dessin avec sa date ; le parent peut le partager ou le supprimer.
class ParentGalleryScreen extends ConsumerWidget {
  const ParentGalleryScreen({super.key, this.childKey, this.childName});

  /// Un enfant précis (thérapeute) ; `null` : l'enfant actif du parent.
  final ChildKey? childKey;
  final String? childName;

  bool get _readOnly => childKey != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = childKey;
    final drawings =
        (key == null
                ? ref.watch(drawingsProvider)
                : ref.watch(childDrawingsProvider(key)))
            .value ??
        const <Drawing>[];
    final child = ref.watch(selectedChildProvider);
    final name = childName ?? child?.firstName ?? '';
    final dates = DateFormat.yMMMEd(context.locale.toString()).add_Hm();

    return Scaffold(
      appBar: AppBar(),
      body: ParentPage(
        children: [
          PageHeader(
            title: 'drawing.parent.title'.tr(),
            subtitle: 'drawing.parent.count'.tr(
              args: [name, '${drawings.length}'],
            ),
          ),
          const SizedBox(height: 16),
          if (drawings.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'drawing.parent.empty'.tr(),
                textAlign: TextAlign.center,
                style: ParentTheme.body(15, color: ParentColors.textMuted),
              ),
            )
          else
            GridView.extent(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.8,
              children: [
                for (final drawing in drawings)
                  ParentCard(
                    padding: const EdgeInsets.all(8),
                    onTap: () => _openViewer(
                      context,
                      drawing,
                      onShare: () => _share(context, drawing, name),
                      onDelete: _readOnly
                          ? null
                          : () => _delete(context, ref, drawing),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: ColoredBox(
                              color: Colors.white,
                              child: PictogramImage(drawing.image),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          drawing.isColoring
                              ? 'drawing.pages.${drawing.page}'.tr()
                              : 'drawing.free'.tr(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ParentTheme.body(14, weight: FontWeight.w600),
                        ),
                        Text(
                          dates.format(drawing.createdAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _share(
    BuildContext context,
    Drawing drawing,
    String name,
  ) async {
    final comma = drawing.image.indexOf(',');
    final mime = drawing.image.substring(5, drawing.image.indexOf(';'));
    final bytes = base64Decode(drawing.image.substring(comma + 1));
    final extension = mime == 'image/png' ? 'png' : 'jpg';
    await SharePlus.instance.share(
      ShareParams(
        text: 'drawing.parent.share_text'.tr(args: [name]),
        files: [
          XFile.fromData(
            bytes,
            mimeType: mime,
            name: 'dessin-${drawing.id}.$extension',
          ),
        ],
      ),
    );
  }

  /// Renvoie `true` si le dessin est supprimé.
  Future<bool> _delete(
    BuildContext context,
    WidgetRef ref,
    Drawing drawing,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('drawing.parent.delete_title'.tr()),
        content: Text('drawing.parent.delete_text'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('common.delete'.tr()),
          ),
        ],
      ),
    );
    final repository = ref.read(drawingRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (ok != true || repository == null || child == null) return false;
    await repository.delete(child.id, drawing.id);
    return true;
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.drawing,
    required this.label,
    required this.onTap,
  });

  final Drawing drawing;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Card(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ExcludeSemantics(child: PictogramImage(drawing.image)),
          ),
        ),
      ),
    );
  }
}

/// Un dessin en plein écran. Côté parent : partager et supprimer.
Future<void> _openViewer(
  BuildContext context,
  Drawing drawing, {
  VoidCallback? onShare,
  Future<bool> Function()? onDelete,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: AppBar(
          actions: [
            if (onShare != null)
              IconButton(
                tooltip: 'drawing.parent.share'.tr(),
                icon: const Icon(Icons.share_outlined),
                onPressed: onShare,
              ),
            if (onDelete != null)
              IconButton(
                tooltip: 'common.delete'.tr(),
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  if (await onDelete() && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ColoredBox(
                color: Colors.white,
                child: InteractiveViewer(child: PictogramImage(drawing.image)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
