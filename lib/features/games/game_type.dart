import 'package:flutter/material.dart';

import '../../data/models/progress.dart';

/// Les jeux. [id] est le nom enregistré dans les progrès
/// (`children/{childId}/progress`, champ `nom`) et le nom de la route.
///
/// Ceux du menu « Jeux », puis ceux des espaces « Compter »
/// ([isCounting]) et « Lettres » ([isLetters]).
enum GameType {
  emotions('emotions', Icons.mood_rounded, 'assets/pictograms/content.webp'),
  memory('memoire', Icons.style_rounded, 'assets/pictograms/jouer.webp'),
  imageWord('image_mot', Icons.abc_rounded, 'assets/pictograms/manger.webp'),
  sorting('tri', Icons.category_rounded, null),
  sequence('sequence', Icons.format_list_numbered_rounded, null),
  words('range_mots', Icons.short_text_rounded, null),
  sounds('sons', Icons.hearing_rounded, null),
  puzzle('puzzle', Icons.extension_rounded, null),
  mirror('miroir', Icons.face_retouching_natural_rounded, null),
  music('musique', Icons.music_note_rounded, null),
  seekFind('cherche_trouve', Icons.search_rounded, null),
  howMany('combien', Icons.help_outline_rounded, null, isCounting: true),
  showMe('montre_moi', Icons.touch_app_rounded, null, isCounting: true),
  basket('panier', Icons.shopping_basket_rounded, null, isCounting: true),
  findLetter('trouve_lettre', Icons.hearing_rounded, null, isLetters: true),
  firstLetter('premiere_lettre', Icons.abc_rounded, null, isLetters: true);

  const GameType(
    this.id,
    this.icon,
    this.cover, {
    this.isCounting = false,
    this.isLetters = false,
  });

  final String id;
  final IconData icon;

  /// Grande image du jeu dans le menu ; `null` = formes dessinées.
  final String? cover;

  /// Un jeu de l'espace « Compter » (progrès de type `compter`).
  final bool isCounting;

  /// Un jeu de l'espace « Lettres » (progrès de type `lettres`).
  final bool isLetters;

  /// Le type des progrès de ce jeu (`jeu`, `compter`, `lettres` ou
  /// `phrase-jeu`).
  String get progressType => isCounting
      ? progressTypeCounting
      : isLetters
      ? progressTypeLetters
      : this == words
      ? progressTypeSentenceGame
      : progressTypeGame;

  /// Les jeux du menu « Jeux ». Le coin musique a son propre espace
  /// (carte « Musique » de l'accueil).
  static List<GameType> get menuGames => values
      .where((game) => !game.isCounting && !game.isLetters && game != music)
      .toList();

  /// Les jeux de l'espace « Compter ».
  static List<GameType> get countingGames =>
      values.where((game) => game.isCounting).toList();

  /// Les jeux de l'espace « Lettres ».
  static List<GameType> get lettersGames =>
      values.where((game) => game.isLetters).toList();

  /// Clé de traduction du nom du jeu (module `games`).
  String get titleKey => 'games.titles.$id';

  static GameType? fromId(String id) {
    for (final type in values) {
      if (type.id == id) return type;
    }
    return null;
  }
}
