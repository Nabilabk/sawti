import 'dart:math';

import '../../../data/models/pictogram.dart';
import '../../../data/models/pictogram_category.dart';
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

/// Les catégories du jeu, les mêmes que dans « Toutes les images » de
/// « Parler » (celles de l'app et celles du parent), avec leurs mots :
/// seulement celles qui ont au moins 2 mots différents.
Map<String, List<Pictogram>> imageWordGroups(
  List<Pictogram> all,
  List<PictogramCategory> custom,
  String language,
) {
  String label(Pictogram p) =>
      (language == 'ar' ? p.labelAr : p.labelFr).trim();
  final groups = groupByCategory(all, custom);
  return {
    for (final MapEntry(:key, :value) in groups.entries)
      if ({
            for (final p in value)
              if (label(p).isNotEmpty) label(p),
          }.length >=
          2)
        key: value,
  };
}

/// Un mot raté revient [missedWeight] fois plus souvent qu'un autre.
const int missedWeight = 3;

/// Les 10 questions d'une partie du jeu image–mot.
///
/// [pool] contient les pictogrammes de l'enfant, les mêmes que dans
/// « Parler ». Les mots à trouver sont ceux de [category] (ou [words], la
/// liste d'une catégorie de [imageWordGroups]) ; les autres choix viennent
/// d'abord de la même catégorie, puis des autres si elle est trop petite.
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
  List<Pictogram>? words,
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
  final wanted = {for (final p in words ?? const <Pictogram>[]) p.id};
  final inCategory = usable
      .where(
        (p) => words != null ? wanted.contains(p.id) : p.category == category,
      )
      .toList();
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
    final ids = {for (final p in inCategory) p.id};
    final others = usable.where((p) => !ids.contains(p.id)).toList()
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
