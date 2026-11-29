import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'dart:ui' as ui;
import '../../core/pictogram_image.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/arasaac_service.dart';
import '../../data/sentence_words.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import 'category_widgets.dart';

/// Onglet « Chercher » : recherche dans la banque ARASAAC, un appui
/// ajoute le pictogramme à l'enfant actif.
class ArasaacSearchTab extends ConsumerStatefulWidget {
  const ArasaacSearchTab({super.key, this.category});

  /// Catégorie proposée ; un seul pictogramme est alors attendu, et renvoyé.
  final String? category;

  @override
  ConsumerState<ArasaacSearchTab> createState() => _ArasaacSearchTabState();
}

class _ArasaacSearchTabState extends ConsumerState<ArasaacSearchTab> {
  final _controller = TextEditingController();
  Future<List<ArasaacResult>>? _future;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() {
    final word = _controller.text.trim();
    if (word.isEmpty) return;
    FocusScope.of(context).unfocus();
    final language = context.locale.languageCode;
    setState(() {
      _future = ref.read(arasaacServiceProvider).search(word, language);
    });
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _add(ArasaacResult result) async {
    final repository = ref.read(pictogramRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;

    final language = context.locale.languageCode;
    final other = language == 'ar' ? 'fr' : 'ar';
    final otherLabel =
        await ref.read(arasaacServiceProvider).labelIn(result.id, other);
    if (!mounted) return;

    final fr = language == 'fr' ? result.keyword : (otherLabel ?? '');
    final ar = language == 'ar' ? result.keyword : (otherLabel ?? '');

    final choice = await showDialog<_Choice>(
      context: context,
      builder: (_) => _AddDialog(
        imageUrl: result.imageUrl,
        labelFr: fr,
        labelAr: ar,
        category: widget.category ?? addableCategories.first,
      ),
    );
    if (choice == null || !mounted) return;

    try {
      final pictogram = await repository.addPictogramFromUrl(
        childId: child.id,
        labelFr: choice.labelFr,
        labelAr: choice.labelAr,
        category: choice.category,
        imageUrl: result.imageUrl,
        audioUrl: choice.audioUrl,
      );
      if (!mounted) return;
      if (widget.category != null) return context.pop(pictogram);
      _message('parent.searchAdded'.tr());
    } catch (_) {
      if (mounted) _message('parent.addPictogramError'.tr());
    }
  }

  Widget _results() {
    final future = _future;
    if (future == null) {
      return EmptyState(
        message: 'parent.searchHint'.tr(),
        icon: Icons.search,
      );
    }
    return FutureBuilder<List<ArasaacResult>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const LoadingView();
        }
        final error = snapshot.error;
        if (error is ArasaacOfflineException) {
          return EmptyState(
            message: 'parent.searchOffline'.tr(),
            icon: Icons.wifi_off,
          );
        }
        if (error != null) {
          return EmptyState(
            message: 'parent.searchError'.tr(),
            icon: Icons.error_outline,
          );
        }
        final results = snapshot.data ?? const [];
        if (results.isEmpty) {
          return EmptyState(
            message: 'parent.searchNoResults'.tr(),
            icon: Icons.search_off,
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 150,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.85,
          ),
          itemCount: results.length,
          itemBuilder: (context, index) {
            final result = results[index];
            return Card(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _add(result),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      Expanded(child: PictogramImage(result.imageUrl)),
                      const SizedBox(height: 4),
                      Text(
                        result.keyword,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: TextField(
            controller: _controller,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              labelText: 'parent.searchLabel'.tr(),
              suffixIcon: IconButton(
                tooltip: 'parent.searchLabel'.tr(),
                icon: const Icon(Icons.search),
                onPressed: _search,
              ),
            ),
          ),
        ),
        Expanded(child: _results()),
      ],
    );
  }
}

class _Choice {
  const _Choice(this.labelFr, this.labelAr, this.category, this.audioUrl);
  final String labelFr;
  final String labelAr;
  final String category;
  final String audioUrl;
}

/// Confirmation : mots FR/AR préremplis (modifiables) et catégorie.
class _AddDialog extends StatefulWidget {
  const _AddDialog({
    required this.imageUrl,
    required this.labelFr,
    required this.labelAr,
    required this.category,
  });

  final String category;
  final String imageUrl;
  final String labelFr;
  final String labelAr;

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  late final _fr = TextEditingController(text: widget.labelFr);
  late final _ar = TextEditingController(text: widget.labelAr);
  late String _category = widget.category;
  String _audio = '';
  bool _invalid = false;

  @override
  void dispose() {
    _fr.dispose();
    _ar.dispose();
    super.dispose();
  }

  void _confirm() {
    final fr = _fr.text.trim();
    final ar = _ar.text.trim();
    if (fr.isEmpty || ar.isEmpty) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(_Choice(fr, ar, _category, _audio));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('parent.addPictogramTitle'.tr()),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 120,
              height: 120,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: PictogramImage(widget.imageUrl),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _fr,
              decoration: InputDecoration(
                labelText: 'parent.wordFrench'.tr(),
                errorText:
                    _invalid && _fr.text.trim().isEmpty
                        ? 'parent.wordFrenchRequired'.tr()
                        : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ar,
                            textDirection: ui.TextDirection.rtl,
              decoration: InputDecoration(
                labelText: 'parent.wordArabic'.tr(),
                errorText:
                    _invalid && _ar.text.trim().isEmpty
                        ? 'parent.wordArabicRequired'.tr()
                        : null,
              ),
            ),
            const SizedBox(height: 12),
            CategoryField(
              value: _category,
              onChanged: (value) => setState(() => _category = value),
            ),
            const SizedBox(height: 12),
            VoiceField(
              audioUrl: _audio,
              image: widget.imageUrl,
              label: () => context.locale.languageCode == 'ar'
                  ? _ar.text
                  : _fr.text,
              onChanged: (audio) => setState(() => _audio = audio),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => context.pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: _confirm,
          child: Text('parent.save'.tr()),
        ),
      ],
    );
  }
}