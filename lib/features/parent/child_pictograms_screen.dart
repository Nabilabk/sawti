import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';

/// Les pictogrammes de l'enfant actif, vus par le parent, avec le
/// bouton « Ajouter un pictogramme » et un bouton pour en retirer.
class ChildPictogramsScreen extends ConsumerWidget {
  const ChildPictogramsScreen({super.key});

  Future<void> _deletePictogram(
    BuildContext context,
    WidgetRef ref,
    Pictogram pictogram,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
  'parent.removePictogramTitle'.tr(args: [
    context.locale.languageCode == 'ar'
        ? pictogram.labelAr
        : pictogram.labelFr,
  ]),
),
        content: Text('parent.removePictogramConfirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('parent.removePictogram'.tr()),
          ),
        ],
      ),
    );
    final repository = ref.read(pictogramRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (confirmed != true || repository == null || child == null) return;
    try {
      await repository.deletePictogram(child.id, pictogram.id);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('parent.removePictogramError'.tr()),
        ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final pictograms = ref.watch(pictogramsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          child == null ? 'Pictogrammes' : 'parent.childPictograms'.tr(args: [child.firstName],),
        ),
      ),
      floatingActionButton: child == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => context.go(AppRoutes.addPictogram),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text('parent.add'.tr()),
            ),
      body: SafeArea(
        child: pictograms.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Text('parent.loadPictogramsError'.tr()),
          ),
          data: (list) => GridView.builder(
            // Laisse la place au bouton « Ajouter ».
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.85,
            ),
            itemCount: list.length,
            itemBuilder: (context, index) {
              final pictogram = list[index];
              return _PictogramCard(
                pictogram: pictogram,
                onDelete: () => _deletePictogram(context, ref, pictogram),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PictogramCard extends StatelessWidget {
  const _PictogramCard({required this.pictogram, required this.onDelete});

  final Pictogram pictogram;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Expanded(child: PictogramImage(pictogram.image)),
                const SizedBox(height: 4),
                Text(
  context.locale.languageCode == 'ar'
      ? pictogram.labelAr
      : pictogram.labelFr,
  textAlign: TextAlign.center,
  maxLines: 1,
  overflow: TextOverflow.ellipsis,
  style: Theme.of(context).textTheme.titleSmall,
),
              ],
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton.filledTonal(
              tooltip: 'parent.removePictogram'.tr(),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close, size: 20),
              onPressed: onDelete,
            ),
          ),
        ],
      ),
    );
  }
}
