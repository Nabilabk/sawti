import 'dart:convert';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/pictogram_category.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/sentence_words.dart';
import '../communication/sentence_state.dart';
import 'voice_recorder_sheet.dart';

/// Le nom d'une catégorie : traduit pour celles de l'app, écrit par le
/// parent pour les siennes.
String categoryLabel(
  BuildContext context,
  String category,
  List<PictogramCategory> custom,
) {
  for (final c in custom) {
    if (c.id == category) return c.label(context.locale.languageCode);
  }
  final key = 'communication.categories.$category';
  final label = key.tr();
  if (label != key) return label;
  // Catégorie du parent supprimée : il ne reste que son id.
  if (RegExp(r'^[A-Za-z0-9]{20}$').hasMatch(category)) {
    return 'categories.other'.tr();
  }
  return category.isEmpty
      ? category
      : category[0].toUpperCase() + category.substring(1);
}

/// Choix de la catégorie d'un pictogramme : celles de l'app (dont actions,
/// aliments et activités), celles du parent, ou une nouvelle.
class CategoryField extends ConsumerWidget {
  const CategoryField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final String value;
  final ValueChanged<String> onChanged;

  static const _new = '__nouvelle__';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom = ref.watch(categoriesProvider).value ?? const [];
    final values = [
      ...addableCategories,
      for (final c in custom) c.id,
      // Une catégorie créée à l'instant, pas encore revenue du dépôt.
      if (!addableCategories.contains(value) &&
          !custom.any((c) => c.id == value))
        value,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          // Nouvelle clé : le champ suit la valeur choisie de l'extérieur.
          key: ValueKey('$value${values.length}'),
          initialValue: value,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'parent.category'.tr()),
          items: [
            for (final category in values)
              DropdownMenuItem(
                value: category,
                child: Text(categoryLabel(context, category, custom)),
              ),
            DropdownMenuItem(
              value: _new,
              child: Row(
                children: [
                  const Icon(Icons.add, size: 20),
                  const SizedBox(width: 8),
                  Flexible(child: Text('categories.new'.tr())),
                ],
              ),
            ),
          ],
          onChanged: (picked) async {
            if (picked == null) return;
            if (picked != _new) return onChanged(picked);
            final created = await context.push<String>(AppRoutes.editCategory);
            // Annulé : on garde la catégorie d'avant.
            onChanged(created ?? value);
          },
        ),
        if (value == sentenceCategoryActions) ...[
          const SizedBox(height: 4),
          Text(
            'categories.action_hint'.tr(),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// La voix d'un pictogramme : celle du parent (enregistrée ici) ou celle
/// de l'app (synthèse vocale).
class VoiceField extends StatelessWidget {
  const VoiceField({
    super.key,
    required this.audioUrl,
    required this.image,
    required this.label,
    required this.onChanged,
  });

  /// Voix enregistrée (`data:audio/...`), ou vide : voix de l'app.
  final String audioUrl;
  final String image;

  /// Le mot montré dans la feuille d'enregistrement.
  final String Function() label;
  final ValueChanged<String> onChanged;

  Future<void> _record(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (context) => VoiceRecorderSheet(
        image: image,
        label: label(),
        currentAudio: audioUrl,
        onSave: (audio, mimeType) async {
          if (audio.length > PictogramRepository.maxVoiceBytes) {
            throw ArgumentError('Voix trop lourde : ${audio.length} octets.');
          }
          onChanged('data:$mimeType;base64,${base64Encode(audio)}');
        },
        onRemove: () async => onChanged(''),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mine = audioUrl.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'categories.voice'.tr(),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              avatar: const Icon(Icons.volume_up_outlined, size: 18),
              label: Text('categories.voice_app'.tr()),
              selected: !mine,
              onSelected: (_) => onChanged(''),
            ),
            ChoiceChip(
              avatar: const Icon(Icons.mic_none_rounded, size: 18),
              label: Text('categories.voice_mine'.tr()),
              selected: mine,
              onSelected: (_) => _record(context),
            ),
          ],
        ),
      ],
    );
  }
}

/// Créer ou modifier une catégorie : un nom en français et en arabe, et au
/// moins 4 pictogrammes. Renvoie l'id de la catégorie.
class CategoryEditorScreen extends ConsumerStatefulWidget {
  const CategoryEditorScreen({super.key, this.category});

  final PictogramCategory? category;

  @override
  ConsumerState<CategoryEditorScreen> createState() =>
      _CategoryEditorScreenState();
}

class _CategoryEditorScreenState extends ConsumerState<CategoryEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _fr = TextEditingController(text: widget.category?.labelFr);
  late final _ar = TextEditingController(text: widget.category?.labelAr);
  late final Set<String> _ids = {...?widget.category?.pictogramIds};
  String _filter = '';
  bool _saving = false;

  @override
  void dispose() {
    _fr.dispose();
    _ar.dispose();
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  String? _required(String? value) =>
      (value?.trim() ?? '').isEmpty ? 'categories.name_required'.tr() : null;

  Future<void> _addNew() async {
    final created = await context.push<Pictogram>(
      AppRoutes.addPictogram,
      extra: addableCategories.first,
    );
    if (created == null || !mounted) return;
    setState(() => _ids.add(created.id));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_ids.length < PictogramCategory.minPictograms) {
      _message('categories.min'.tr());
      return;
    }
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(categoryRepositoryProvider);
    if (child == null || repository == null) return;
    setState(() => _saving = true);
    try {
      final id = await repository.save(
        child.id,
        PictogramCategory(
          id: widget.category?.id ?? '',
          labelFr: _fr.text.trim(),
          labelAr: _ar.text.trim(),
          pictogramIds: _ids.toList(),
          createdAt: widget.category?.createdAt ?? DateTime.now(),
        ),
      );
      if (mounted) context.pop(id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message('categories.save_error'.tr());
    }
  }

  @override
  Widget build(BuildContext context) {
    final arabic = context.locale.languageCode == 'ar';
    final all = ref.watch(allPictogramsProvider);
    final groups = groupByCategory(all, const []);
    final query = _filter.trim().toLowerCase();
    final shown = [
      for (final list in groups.values)
        for (final p in list)
          if (query.isEmpty ||
              p.labelFr.toLowerCase().contains(query) ||
              p.labelAr.contains(query))
            p,
    ];
    const min = PictogramCategory.minPictograms;
    final enough = _ids.length >= min;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.category == null
              ? 'categories.new'.tr()
              : 'categories.edit'.tr(),
        ),
      ),
      // Toujours visible, même avec beaucoup d'images.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    enough ? Icons.check_circle : Icons.info_outline,
                    color: enough ? ParentColors.green : ParentColors.amber,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'categories.selected'.tr(
                        args: ['${_ids.length}', '$min'],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _saving || !enough ? null : _save,
                child: Text('parent.save'.tr()),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Form(
              key: _formKey,
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverList.list(
                      children: [
                        TextFormField(
                          controller: _fr,
                          textDirection: TextDirection.ltr,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            labelText: 'categories.name_fr'.tr(),
                          ),
                          validator: _required,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _ar,
                          textDirection: TextDirection.rtl,
                          decoration: InputDecoration(
                            labelText: 'categories.name_ar'.tr(),
                          ),
                          validator: _required,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _addNew,
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: Text('categories.new_picture'.tr()),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          onChanged: (value) => setState(() => _filter = value),
                          decoration: InputDecoration(
                            hintText: 'categories.filter'.tr(),
                            prefixIcon: const Icon(Icons.search),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid.builder(
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 130,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.85,
                          ),
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final p = shown[index];
                        final selected = _ids.contains(p.id);
                        return Semantics(
                          selected: selected,
                          child: Card(
                            margin: EdgeInsets.zero,
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: selected
                                    ? ParentColors.green
                                    : ParentColors.border,
                                width: selected ? 3 : 1,
                              ),
                            ),
                            child: InkWell(
                              key: ValueKey('cat_${p.id}'),
                              onTap: () => setState(
                                () => selected
                                    ? _ids.remove(p.id)
                                    : _ids.add(p.id),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  children: [
                                    Expanded(child: PictogramImage(p.image)),
                                    const SizedBox(height: 4),
                                    Text(
                                      arabic ? p.labelAr : p.labelFr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
