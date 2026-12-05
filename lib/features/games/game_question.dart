import 'package:flutter/widgets.dart';

/// Un choix de réponse : une image, un mot écrit, ou un dessin.
class GameChoice {
  const GameChoice({required this.id, this.image, this.label, this.visual});

  final String id;

  /// Image du pictogramme (`assets/...`, `data:...` ou `https://...`).
  final String? image;

  /// Mot écrit (niveau 3 du jeu image–mot). Avec [visual], c'est le texte
  /// lu par le lecteur d'écran.
  final String? label;

  /// Dessin à la place d'une image (un groupe d'objets à compter).
  final WidgetBuilder? visual;
}

/// Une question d'un jeu : une consigne (texte affiché et lu à voix
/// haute), une cible facultative (image de scène ou pictogramme à nommer),
/// 2 à 4 choix et la bonne réponse.
class GameQuestion {
  GameQuestion({
    required this.instruction,
    required this.choices,
    required this.answerId,
    this.speech,
    this.target,
    this.targetVisual,
    this.targetVoice,
    this.targetSound,
  }) : assert(choices.length >= 2 && choices.length <= 4),
       assert(choices.any((choice) => choice.id == answerId));

  /// Consigne écrite, par exemple « Montre-moi : content ».
  final String instruction;

  /// Ce que dit la voix, si ce n'est pas exactement [instruction].
  final String? speech;

  /// Image affichée au-dessus des choix, ou `null`.
  final String? target;

  /// Dessin affiché au-dessus des choix à la place de [target] (les objets
  /// à compter du jeu « Combien ? »).
  final WidgetBuilder? targetVisual;

  /// Voix enregistrée par le parent pour le mot de la question, jouée à la
  /// place de la synthèse vocale si elle existe.
  final String? targetVoice;

  /// Son court de l'app à faire écouter (jeu des sons), joué après la
  /// consigne.
  final String? targetSound;

  final List<GameChoice> choices;

  /// Id du bon choix.
  final String answerId;

  String get spoken => speech ?? instruction;

  bool isCorrect(String choiceId) => choiceId == answerId;
}
