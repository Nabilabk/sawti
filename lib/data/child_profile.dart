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

String avatarAsset(String id) => 'assets/avatars/$id.png';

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