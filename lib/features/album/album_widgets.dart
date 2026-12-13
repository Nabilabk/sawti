import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/pictogram_image.dart';
import '../../data/models/badge.dart';
import 'album_entries.dart';

/// Or doux du tour des badges gagnés.
const Color badgeGold = Color(0xFFE9B949);

/// Matrice qui passe l'image en gris (badge pas encore gagné).
const _greyscale = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
]);

/// Un badge rond ; en gris tant qu'il n'est pas gagné.
class BadgeMedal extends StatelessWidget {
  const BadgeMedal({
    super.key,
    required this.badge,
    required this.size,
    this.earned = true,
  });

  final BadgeSeed badge;
  final double size;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    final image = PictogramImage(badge.image);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.17),
      decoration: BoxDecoration(
        // Fond blanc : certaines images ont des contours noirs.
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: earned ? badgeGold : Theme.of(context).disabledColor,
          width: size * 0.055,
        ),
      ),
      child: earned
          ? image
          : Opacity(
              opacity: 0.45,
              child: ColorFiltered(colorFilter: _greyscale, child: image),
            ),
    );
  }
}

/// Icône et couleur d'un souvenir (les dessins et les badges montrent leur
/// image).
({IconData icon, Color color}) albumStyle(AlbumKind kind) => switch (kind) {
  AlbumKind.badge => (icon: Icons.emoji_events_rounded, color: badgeGold),
  AlbumKind.drawing => (
    icon: Icons.brush_rounded,
    color: const Color(0xFFC8577E),
  ),
  AlbumKind.sentence => (
    icon: Icons.chat_bubble_rounded,
    color: const Color(0xFF4A86C5),
  ),
  AlbumKind.number => (
    icon: Icons.onetwothree_rounded,
    color: const Color(0xFFB8710C),
  ),
  AlbumKind.letter => (icon: Icons.abc_rounded, color: const Color(0xFF7A5BC0)),
  AlbumKind.routine => (
    icon: Icons.check_circle_rounded,
    color: const Color(0xFF3E9A5A),
  ),
};

/// Le texte d'un souvenir, dans la langue de l'app. [arabicSentences] :
/// phrase en français → la même en arabe (les activités ne gardent que le
/// français).
String albumText(
  AlbumEntry entry,
  String language, {
  Map<String, String> arabicSentences = const {},
}) => switch (entry.kind) {
  AlbumKind.badge => entry.badge?.name(language) ?? '',
  AlbumKind.drawing => entry.drawing?.text(language) ?? '',
  AlbumKind.sentence =>
    language == 'ar'
        ? arabicSentences[entry.label] ?? entry.label
        : entry.label,
  AlbumKind.number => 'album.number'.tr(args: [entry.label]),
  AlbumKind.letter => 'album.letter'.tr(args: [entry.label]),
  AlbumKind.routine => 'album.routine'.tr(args: [entry.label]),
};
