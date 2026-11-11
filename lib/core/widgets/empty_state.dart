import 'package:flutter/material.dart';

import '../pictogram_image.dart';

/// Image (ou icône) et message doux, quand il n'y a rien à afficher.
/// [message] est déjà traduit : il vient de l'écran qui utilise ce composant.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.image,
    this.icon = Icons.inbox_outlined,
  });

  final String message;

  /// Chemin d'un pictogramme (`assets/...`). Sinon, [icon] est affichée.
  final String? image;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imagePath = image;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (imagePath != null)
              // Fond blanc : les pictogrammes ont des contours noirs.
              Container(
                width: 140,
                height: 140,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: PictogramImage(imagePath),
              )
            else
              Icon(icon, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}
