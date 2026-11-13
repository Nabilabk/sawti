import 'dart:math';

import '../../../data/models/pictogram.dart';
import '../game_question.dart';
import '../game_rules.dart';
import '../game_strings.dart';

/// Les catégories proposées avant une partie du jeu image–mot.
const List<String> imageWordCategories = [
  'besoins',
  'personnes',
  'lieux',
  'routine',
];

/// Un mot raté revient [missedWeight] fois plus souvent qu'un autre.
const int missedWeight = 3;

/// Les 10 questions d'une partie du jeu image–mot.
///
/// [pool] contient les pictogrammes de l'enfant (ceux de base et les
/// photos ajoutées par le parent). Les mots à trouver sont ceux de
/// [category] ; les autres choix viennent d'abord de la même catégorie,
/// puis des autres si elle est trop petite.
///
/// Niveaux 1 et 2 : la voix dit le mot, l'enfant touche la bonne image
/// (2 ou 3 images). Niveau 3 : l'image s'affiche, l'enfant choisit le bon
/// mot écrit parmi 4.
///
/// Les mots de [missed] (ratés lors des parties précédentes) reviennent
/// plus souvent.
List<GameQuestion> buildImageWordQuestions({
  required List<Pictogram> pool,
  required String category,
  required int level,
  required GameStrings strings,
  required Random random,
  List<String> missed = const [],
}) {
  final language = strings.language;
  String label(Pictogram p) => language == 'ar' ? p.labelAr : p.labelFr;

  // Un seul pictogramme par mot, et seulement ceux qui ont un mot.
  final seen = <String>{};
  final usable = [
    for (final p in pool)
      if (label(p).trim().isNotEmpty && seen.add(label(p).trim())) p,
  ];
  final inCategory = usable.where((p) => p.category == category).toList();
  if (inCategory.isEmpty || usable.length < 2) return const [];

  final choiceCount = min(GameRules.choicesForLevel(level), usable.length);

  // Les mots ratés sont mis plusieurs fois dans le sac.
  final weighted = [
    for (final p in inCategory)
      for (var i = 0; i < (missed.contains(p.id) ? missedWeight : 1); i++) p,
  ];
  final targets = drawWithoutRepeat(
    weighted,
    GameRules.questionsPerGame,
    random,
  );

  List<Pictogram> choicesFor(Pictogram answer) {
    final sameCategory = inCategory.where((p) => p.id != answer.id).toList()
      ..shuffle(random);
    final others = usable.where((p) => p.category != category).toList()
      ..shuffle(random);
    return [answer, ...sameCategory, ...others].take(choiceCount).toList()
      ..shuffle(random);
  }

  return [
    for (final answer in targets)
      if (level >= 3)
        GameQuestion(
          instruction: strings.get('image_word.which_word'),
          target: answer.image,
          choices: [
            for (final p in choicesFor(answer))
              GameChoice(id: p.id, label: label(p)),
          ],
          answerId: answer.id,
        )
      else
        GameQuestion(
          instruction: strings.get('image_word.touch', {'word': label(answer)}),
          targetVoice: answer.hasVoice ? answer.audioUrl : null,
          choices: [
            for (final p in choicesFor(answer))
              GameChoice(id: p.id, image: p.image),
          ],
          answerId: answer.id,
        ),
  ];
}
