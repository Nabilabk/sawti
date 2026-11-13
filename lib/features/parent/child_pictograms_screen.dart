import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import 'space/parent_space_widgets.dart';
import 'voice_recorder_sheet.dart';

/// Onglet « Pictos » : le tableau de pictogrammes de l'enfant actif, filtré
/// par catégorie, avec « Ajouter » et « Retirer ».
class ChildPictogramsScreen extends ConsumerStatefulWidget {
  const ChildPictogramsScreen({super.key});

  @override
  ConsumerState<ChildPictogramsScreen> createState() =>
      _ChildPictogramsScreenState();
}

class _ChildPictogramsScreenState extends ConsumerState<ChildPictogramsScreen> {
  /// Catégorie affichée, ou `null` pour toutes.
  String? _category;

  String _label(Pictogram pictogram) => context.locale.languageCode == 'ar'
      ? pictogram.labelAr
      : pictogram.labelFr;

  Future<void> _delete(Pictogram pictogram) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'parent.removePictogramTitle'.tr(args: [_label(pictogram)]),
        ),
        content: Text('parent.removePictogramConfirmation'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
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
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('parent.removePictogramError'.tr())),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    final pictograms = ref.watch(pictogramsProvider);
    final list = pictograms.value ?? const <Pictogram>[];
    final categories = {
      for (final p in list)
        if (p.category.isNotEmpty) p.category,
    }.toList();
    final shown = _category == null
        ? list
        : list.where((p) => p.category == _category).toList();

    return Scaffold(
      body: ParentPage(
        children: [
          PageHeader(
            title: 'space.pictos.title'.tr(),
            subtitle: child == null
                ? null
                : 'space.pictos.count'.tr(
                    args: [child.firstName, '${list.length}'],
                  ),
            action: child == null
                ? null
                : FilledButton.icon(
                    onPressed: () => context.push(AppRoutes.addPictogram),
                    icon: const Icon(Icons.add, size: 20),
                    label: Text('space.pictos.add'.tr()),
                  ),
          ),
          const SizedBox(height: 16),
          if (categories.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final category in <String?>[null, ...categories])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text(
                          category == null
                              ? 'space.pictos.all'.tr()
                              : _categoryLabel(category),
                        ),
                        selected: _category == category,
                        onSelected: (_) => setState(() => _category = category),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (pictograms.isLoading && list.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (pictograms.hasError && list.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'parent.loadPictogramsError'.tr(),
                textAlign: TextAlign.center,
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = (constraints.maxWidth / 120).floor().clamp(
                  3,
                  6,
                );
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.82,
                  ),
                  itemCount: shown.length,
                  itemBuilder: (context, index) {
                    final pictogram = shown[index];
                    return _PictogramCard(
                      pictogram: pictogram,
                      label: _label(pictogram),
                      onDelete: () => _delete(pictogram),
                      onOpen: () => showPictogramSheet(context, pictogram),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }

  /// Nom traduit de la catégorie (clés du module communication).
  static String _categoryLabel(String category) {
    final key = 'communication.categories.$category';
    final label = key.tr();
    if (label != key) return label;
    return category.isEmpty
        ? category
        : category[0].toUpperCase() + category.substring(1);
  }
}

class _PictogramCard extends StatelessWidget {
  const _PictogramCard({
    required this.pictogram,
    required this.label,
    required this.onDelete,
    required this.onOpen,
  });

  final Pictogram pictogram;
  final String label;
  final VoidCallback onDelete;

  /// Ouvre la fiche du pictogramme (voix du parent).
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: const EdgeInsets.all(8),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: ParentColors.pictoBackground,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: PictogramImage(pictogram.image),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(13.5, weight: FontWeight.w600),
                ),
              ],
            ),
            // Petit bouton dans le coin, pour ne pas cacher l'image.
            PositionedDirectional(
              top: -6,
              end: -6,
              child: IconButton(
                tooltip: 'parent.removePictogram'.tr(),
                iconSize: 16,
                color: ParentColors.textMuted,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: ParentColors.border),
                  minimumSize: const Size(28, 28),
                  fixedSize: const Size(28, 28),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                icon: const Icon(Icons.close),
                onPressed: onDelete,
              ),
            ),
            // Petit micro : ce pictogramme a la voix du parent.
            if (pictogram.hasVoice)
              PositionedDirectional(
                top: 2,
                start: 2,
                child: Tooltip(
                  message: 'voice.has_voice'.tr(),
                  child: const CircleAvatar(
                    radius: 13,
                    backgroundColor: ParentColors.accentSoft,
                    child: Icon(
                      Icons.mic_rounded,
                      size: 16,
                      color: ParentColors.ink,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
