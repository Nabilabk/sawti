import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/pictogram.dart';
import '../../data/pictograms_data.dart' show pictogramCategories;
import '../../data/repositories/pictogram_repository.dart';
import 'picto_tile.dart';

/// Tableau de communication : les pictogrammes de l'enfant actif,
/// répartis par catégorie. Toucher une image fait dire le mot.
class CommunicationScreen extends ConsumerStatefulWidget {
  const CommunicationScreen({super.key});

  @override
  ConsumerState<CommunicationScreen> createState() =>
      _CommunicationScreenState();
}

class _CommunicationScreenState
    extends ConsumerState<CommunicationScreen> {
  /// Langue des mots et de la voix des pictogrammes : fr ou ar.
  String _language = 'fr';

  void _toggleLanguage() {
    setState(() {
      _language = _language == 'fr' ? 'ar' : 'fr';
    });
  }

  @override
  Widget build(BuildContext context) {
    final pictograms = ref.watch(pictogramsProvider).value ?? const [];
    final byCategory = <String, List<Pictogram>>{
      for (final category in pictogramCategories) category: [],
    };
    for (final pictogram in pictograms) {
      byCategory.putIfAbsent(pictogram.category, () => []).add(pictogram);
    }
    final categories = [
      for (final category in pictogramCategories)
        if (byCategory[category]!.isNotEmpty) category,
    ];

    return DefaultTabController(
      length: categories.isEmpty ? 1 : categories.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text('communication.title'.tr()),
          actions: [
            Tooltip(
              message: 'common.language'.tr(),
              child: TextButton(
                onPressed: _toggleLanguage,
                child: Text(_language == 'fr' ? 'FR' : 'AR'),
              ),
            ),
            const SizedBox(width: 8),
          ],
          bottom: categories.isEmpty
              ? null
              : TabBar(
                  isScrollable: true,
                  tabs: [
                    for (final category in categories)
                      Tab(text: _categoryLabel(category)),
                  ],
                ),
        ),
        body: SafeArea(
          child: categories.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Pas encore de pictogramme, demande à papa ou maman.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : TabBarView(
                  children: [
                    for (final category in categories)
                      _PictogramGrid(
                        pictograms: byCategory[category]!,
                        language: _language,
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

String _categoryLabel(String category) {
  if (category.isEmpty) return category;
  return category[0].toUpperCase() + category.substring(1);
}

class _PictogramGrid extends StatelessWidget {
  const _PictogramGrid({required this.pictograms, required this.language});

  final List<Pictogram> pictograms;
  final String language;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: pictograms.length,
      itemBuilder: (context, index) {
        return PictoTile(
          pictogram: pictograms[index],
          language: language,
        );
      },
    );
  }
}
