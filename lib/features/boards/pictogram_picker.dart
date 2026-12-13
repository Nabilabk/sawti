import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/pictogram_category.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/sentence_words.dart';
import '../communication/sentence_state.dart';
import '../parent/category_widgets.dart';
import '../../core/widgets/empty_state.dart';

/// Choisir un pictogramme (côté parent) : ceux de l'enfant et de l'app,
/// rangés par catégorie, ou une **nouvelle image** (photo ou recherche
/// ARASAAC, avec la voix du parent ou celle de l'app). Renvoie le
/// pictogramme choisi, ou `null`.
///
/// - [first] : catégories montrées en premier ;
/// - [newCategory] : catégorie proposée pour une nouvelle image ;
/// - [pictograms] : la liste à proposer (par défaut, ceux de l'enfant actif
///   et de l'app) ;
/// - [allowNew] : montrer « Nouvelle image ».
Future<Pictogram?> showPictogramPicker(
  BuildContext context, {
  String? title,
  List<String> first = const [],
  String? newCategory,
  List<Pictogram>? pictograms,
  bool allowNew = true,
}) {
  return showModalBottomSheet<Pictogram>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => PictogramPicker(
      title: title,
      first: first,
      newCategory: newCategory ?? first.firstOrNull ?? addableCategories.first,
      pictograms: pictograms,
      allowNew: allowNew,
    ),
  );
}

class PictogramPicker extends ConsumerStatefulWidget {
  const PictogramPicker({
    super.key,
    required this.newCategory,
    this.title,
    this.first = const [],
    this.pictograms,
    this.allowNew = true,
  });

  final String? title;
  final List<String> first;
  final String newCategory;

  /// Pictogrammes proposés ; `null` : ceux de l'enfant actif et de l'app.
  final List<Pictogram>? pictograms;
  final bool allowNew;

  @override
  ConsumerState<PictogramPicker> createState() => _PictogramPickerState();
}

class _PictogramPickerState extends ConsumerState<PictogramPicker> {
  /// Catégorie montrée ; la première par défaut.
  String? _category;
  String _query = '';

  Future<void> _new() async {
    final created = await context.push<Pictogram>(
      AppRoutes.addPictogram,
      extra: widget.newCategory,
    );
    if (created != null && mounted) Navigator.of(context).pop(created);
  }

  @override
  Widget build(BuildContext context) {
    final arabic = context.locale.languageCode == 'ar';
    final custom = ref.watch(categoriesProvider).value ?? const [];
    final groups = groupByCategory(
      widget.pictograms ?? ref.watch(allPictogramsProvider),
      custom,
      first: widget.first,
    );
    final category = groups.containsKey(_category)
        ? _category
        : groups.keys.firstOrNull;
    final query = _query.trim().toLowerCase();
    // Recherche : dans toutes les catégories (une image une seule fois).
    final shown = query.isEmpty
        ? groups[category] ?? const <Pictogram>[]
        : {
            for (final list in groups.values)
              for (final p in list)
                if (p.labelFr.toLowerCase().contains(query) ||
                    p.labelAr.contains(query))
                  p.id: p,
          }.values.toList();

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title ?? 'boards.choose_picture'.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (widget.allowNew)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: FilledButton.icon(
                  onPressed: _new,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text('categories.new_picture'.tr()),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: TextField(
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'categories.filter'.tr(),
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
            if (query.isEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final c in groups.keys)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(categoryLabel(context, c, custom)),
                          selected: c == category,
                          onSelected: (_) => setState(() => _category = c),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: shown.isEmpty
                  ? EmptyState(
                      message: 'categories.no_result'.tr(),
                      icon: Icons.search_off_rounded,
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 130,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.85,
                          ),
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final p = shown[index];
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: ValueKey('pick_${p.id}'),
                            onTap: () => Navigator.of(context).pop(p),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                children: [
                                  Expanded(child: PictogramImage(p.image)),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      if (p.hasVoice)
                                        const Icon(Icons.mic_rounded, size: 14),
                                      Flexible(
                                        child: Text(
                                          arabic ? p.labelAr : p.labelFr,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
