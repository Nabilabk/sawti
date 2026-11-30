import 'package:flutter/material.dart';

/// Les jeux. [id] est le nom enregistré dans les progrès
/// (`children/{childId}/progress`, champ `nom`) et le nom de la route.
///
/// Les 4 premiers sont dans le menu « Jeux » ; les 3 derniers
/// ([isCounting]) dans l'espace « Compter ».
enum GameType {
  emotions('emotions', Icons.mood_rounded, 'assets/pictograms/content.webp'),
  memory('memoire', Icons.style_rounded, 'assets/pictograms/jouer.webp'),
  imageWord('image_mot', Icons.abc_rounded, 'assets/pictograms/manger.webp'),
  sorting('tri', Icons.category_rounded, null),
  howMany('combien', Icons.help_outline_rounded, null, isCounting: true),
  showMe('montre_moi', Icons.touch_app_rounded, null, isCounting: true),
  basket('panier', Icons.shopping_basket_rounded, null, isCounting: true);

  const GameType(this.id, this.icon, this.cover, {this.isCounting = false});

  final String id;
  final IconData icon;

  /// Grande image du jeu dans le menu ; `null` = formes dessinées.
  final String? cover;

  /// Un jeu de l'espace « Compter » (progrès de type `compter`).
  final bool isCounting;

  /// Les jeux du menu « Jeux ».
  static List<GameType> get menuGames =>
      values.where((game) => !game.isCounting).toList();

  /// Les jeux de l'espace « Compter ».
  static List<GameType> get countingGames =>
      values.where((game) => game.isCounting).toList();

  /// Clé de traduction du nom du jeu (module `games`).
  String get titleKey => 'games.titles.$id';

  static GameType? fromId(String id) {
    for (final type in values) {
      if (type.id == id) return type;
    }
    return null;
  }
}
