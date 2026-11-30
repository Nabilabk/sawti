import 'dart:math' show max, min;

import 'package:flutter/material.dart';

/// Les 8 avatars : pictogrammes ARASAAC dans `assets/avatars/`.
const List<String> avatarIds = [
  'chat',
  'chien',
  'lapin',
  'ours',
  'poisson',
  'oiseau',
  'tortue',
  'lion',
];

String avatarAsset(String id) => 'assets/avatars/$id.webp';

bool isAvatar(String id) => avatarIds.contains(id);

/// Les 5 couleurs préférées, toutes douces. La clé est stockée dans
/// Firestore (`profil.couleurPreferee`).
const Map<String, Color> favoriteColors = {
  'bleu': Color(0xFF7FA7C9),
  'vert': Color(0xFF8FBF9F),
  'violet': Color(0xFFA99BD1),
  'orange': Color(0xFFE8B07A),
  'rose': Color(0xFFE3A1B4),
};

/// La couleur d'un profil : une des 5 couleurs proposées (`bleu`…) ou une
/// couleur libre enregistrée en `#RRGGBB`. `null` si vide ou invalide.
Color? colorFromProfile(String value) {
  final preset = favoriteColors[value];
  if (preset != null) return preset;
  final match = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(value);
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

/// `#RRGGBB`, pour enregistrer une couleur libre dans le profil.
String colorToProfile(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// Texte foncé de l'app (le même que AppTheme.text).
const Color _darkText = Color(0xFF2E3A46);

/// Ratio de contraste WCAG entre deux couleurs : de 1 (aucun) à 21.
/// 4,5 minimum pour un texte bien lisible.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

/// Prépare une couleur libre choisie par le parent :
/// 1. adoucie (saturation 45 % au plus, ni trop sombre ni trop pâle) pour
///    rester calme ;
/// 2. éclaircie si le texte posé dessus (blanc ou foncé) n'est pas assez
///    lisible (contraste < 4,5).
/// [adjusted] : `true` si l'étape 2 a dû changer la couleur (on prévient
/// alors le parent).
({Color color, bool adjusted}) prepareChildColor(Color raw) {
  final hsl = HSLColor.fromColor(raw);
  final soft = hsl
      .withSaturation(hsl.saturation.clamp(0.0, 0.45))
      .withLightness(hsl.lightness.clamp(0.45, 0.80));

  bool readable(HSLColor c) {
    final color = c.toColor();
    return max(
          contrastRatio(color, Colors.white),
          contrastRatio(color, _darkText),
        ) >=
        4.5;
  }

  var fixed = soft;
  while (!readable(fixed) && fixed.lightness < 0.88) {
    fixed = fixed.withLightness(min(fixed.lightness + 0.03, 1.0));
  }
  return (color: fixed.toColor(), adjusted: fixed != soft);
}
