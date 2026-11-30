import 'package:flutter/material.dart';

import '../../../app/parent_theme.dart';
import '../../../core/pictogram_image.dart';

/// Petite image de page, sur le fond des pictogrammes.
class StoryThumbnail extends StatelessWidget {
  const StoryThumbnail({super.key, required this.image, this.size = 64});

  final String image;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ParentColors.pictoBackground,
        borderRadius: BorderRadius.circular(10),
      ),
      child: image.isEmpty
          ? const Icon(Icons.menu_book_outlined, color: ParentColors.textMuted)
          : PictogramImage(image),
    );
  }
}
