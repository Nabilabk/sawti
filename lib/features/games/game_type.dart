import 'package:flutter/material.dart';

/// Les 4 jeux. [id] est le nom enregistré dans les progrès
/// (`children/{childId}/progress`, champ `nom`) et le nom de la route.
enum GameType {
  emotions('emotions', Icons.mood_rounded, 'assets/pictograms/content.png'),
  memory('memoire', Icons.style_rounded, 'assets/pictograms/jouer.png'),
  imageWord('image_mot', Icons.abc_rounded, 'assets/pictograms/manger.png'),
  sorting('tri', Icons.category_rounded, null);

  const GameType(this.id, this.icon, this.cover);

  final String id;
  final IconData icon;

  /// Grande image du jeu dans le menu ; `null` = formes dessinées.
  final String? cover;

  /// Clé de traduction du nom du jeu (module `games`).
  String get titleKey => 'games.titles.$id';

  static GameType? fromId(String id) {
    for (final type in values) {
      if (type.id == id) return type;
    }
    return null;
  }
}
