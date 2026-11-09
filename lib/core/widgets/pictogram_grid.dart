import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/settings_provider.dart';

/// Grille de pictogrammes dont les colonnes s'adaptent à la taille
/// choisie dans les réglages sensoriels. À utiliser pour tout écran
/// qui affiche des pictogrammes à l'enfant.
class PictogramGrid extends ConsumerWidget {
  const PictogramGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  static const double _padding = 16;
  static const double _spacing = 12;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = ref.watch(settingsProvider).tailleImages.pixels;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Largeur minimale d'une case : l'image + 8 px de marge de chaque côté.
        final tileWidth = size + 16;
        final available = constraints.maxWidth - _padding * 2;
        final columns = ((available + _spacing) / (tileWidth + _spacing))
            .floor()
            .clamp(1, itemCount < 1 ? 1 : itemCount)
            .toInt();

        return GridView.builder(
          padding: const EdgeInsets.all(_padding),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: _spacing,
            crossAxisSpacing: _spacing,
            mainAxisExtent: size + 76,
          ),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}