import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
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

  /// Marges de la case autour de l'image (carte et padding).
  static const double _tileChrome = 45;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final size = settings.tailleImages.pixels;

    // Hauteur du mot sous l'image : elle grandit avec la taille du texte
    // (100 à 150 %, et celle du téléphone) pour ne jamais être coupée.
    // Pictogrammes seuls : pas de mot, la case est plus courte.
    final labelHeight = settings.pictosSeuls
        ? 0.0
        : 4 +
              MediaQuery.textScalerOf(context).scale(AppTheme.minFontSize) *
                  1.4;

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
            mainAxisExtent: size + _tileChrome + labelHeight,
          ),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}
