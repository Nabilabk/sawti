import 'dart:math' as math;

import '../../data/models/pictogram.dart';
import '../../data/sentence_words.dart';

/// Ce que le parent imprime.
enum CardTemplate {
  /// Cartes à découper, en grille.
  cards,

  /// Une routine en bande verticale, une case à cocher par étape.
  routine,

  /// « D'abord / Ensuite ».
  firstThen,

  /// Tableau « Je choisis ».
  choice,
}

/// Côté d'une carte, en centimètres.
enum CardSize {
  small(4),
  medium(6),
  large(8);

  const CardSize(this.cm);

  final int cm;
}

/// Le mot écrit sous l'image.
enum CardWords {
  none,
  french,
  arabic,
  both;

  bool get showFrench => this == french || this == both;
  bool get showArabic => this == arabic || this == both;
}

/// Une carte : une image, son mot et son rôle dans la phrase (couleur du
/// bord).
class PrintableCard {
  const PrintableCard({
    required this.image,
    required this.labelFr,
    required this.labelAr,
    required this.role,
  });

  factory PrintableCard.of(Pictogram pictogram) => PrintableCard(
    image: pictogram.image,
    labelFr: pictogram.labelFr,
    labelAr: pictogram.labelAr,
    role: sentenceRoleOf(pictogram),
  );

  final String image;
  final String labelFr;
  final String labelAr;
  final String role;

  /// Les mots à écrire, dans l'ordre (français, puis arabe).
  List<String> words(CardWords words) => [
    if (words.showFrench && labelFr.isNotEmpty) labelFr,
    if (words.showArabic && labelAr.isNotEmpty) labelAr,
  ];
}

/// Tout ce qu'il faut pour dessiner le PDF.
class CardSheet {
  const CardSheet({
    required this.template,
    required this.cards,
    this.size = CardSize.medium,
    this.words = CardWords.both,
    this.roleBorders = true,
    this.title = '',
    this.rtl = false,
  });

  /// Cartes imprimées d'un coup, au plus : au-delà, le PDF devient trop
  /// lourd pour un petit téléphone.
  static const int maxCards = 60;

  /// Feuille A4 et marges, en centimètres.
  static const double pageWidth = 21;
  static const double pageHeight = 29.7;
  static const double margin = 1;

  /// Place gardée en bas de la page pour la consigne de découpe.
  static const double footer = 1;

  /// Largeur de la colonne des cases à cocher et hauteur du titre, dans
  /// la bande d'une routine.
  static const double tickColumn = 1.2;
  static const double stripTitle = 1.2;

  final CardTemplate template;

  /// Les cartes, dans l'ordre. « D'abord / Ensuite » : la première est la
  /// tâche, les autres les récompenses.
  final List<PrintableCard> cards;
  final CardSize size;
  final CardWords words;

  /// Bord coloré selon le rôle du mot (sujet, verbe, objet…).
  final bool roleBorders;

  /// Nom de la routine, écrit en haut de la bande.
  final String title;

  /// Arabe : « D'abord » est à droite.
  final bool rtl;

  static const double _width = pageWidth - 2 * margin;
  static const double _height = pageHeight - 2 * margin - footer;

  /// Grille des cartes : colonnes et lignes par page.
  int get columns => _width ~/ size.cm;
  int get rows => _height ~/ size.cm;
  int get perPage => columns * rows;

  /// Bande d'une routine : étapes par bande et bandes par page.
  int get stepsPerStrip => (_height - stripTitle) ~/ size.cm;
  int get stripsPerPage => _width ~/ (size.cm + tickColumn);

  int get pageCount => switch (template) {
    CardTemplate.cards => (cards.length / perPage).ceil(),
    CardTemplate.routine =>
      ((cards.length / stepsPerStrip).ceil() / stripsPerPage).ceil(),
    CardTemplate.firstThen || CardTemplate.choice => cards.isEmpty ? 0 : 1,
  };
}

/// Coupe [list] en morceaux de [size] éléments (le dernier peut être plus
/// court).
List<List<T>> chunked<T>(List<T> list, int size) => [
  for (var i = 0; i < list.length; i += size)
    list.sublist(i, math.min(i + size, list.length)),
];
