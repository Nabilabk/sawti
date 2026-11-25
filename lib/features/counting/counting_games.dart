import 'dart:math';

import '../../data/models/counting_profile.dart';
import '../games/game_question.dart';
import '../games/game_rules.dart';
import '../games/game_strings.dart';
import 'counting.dart';
import 'train_widgets.dart';

/// Un nombre à retravailler revient [reworkWeight] fois plus souvent.
const int reworkWeight = 3;

/// Les [count] nombres d'une partie, de 1 à [max], sans le même deux fois
/// de suite. Les nombres de [rework] (ratés la dernière fois) reviennent
/// plus souvent.
List<int> drawNumbers({
  required int max,
  required int count,
  required Random random,
  List<int> rework = const [],
}) {
  final weighted = [
    for (var n = 1; n <= max; n++)
      for (var i = 0; i < (rework.contains(n) ? reworkWeight : 1); i++) n,
  ];
  return drawWithoutRepeat(weighted, count, random);
}

/// [answer] et d'autres nombres proches (de 1 à [max]), mélangés : en
/// tout [count] nombres différents. Des nombres proches obligent à
/// vraiment compter.
List<int> nearbyNumbers({
  required int answer,
  required int count,
  required int max,
  required Random random,
}) {
  final others = [
    for (var n = 1; n <= max; n++)
      if (n != answer) n,
  ]..sort((a, b) => (a - answer).abs().compareTo((b - answer).abs()));
  // Parmi les plus proches, un peu de hasard pour ne pas toujours
  // proposer exactement les voisins.
  final close = others.take(count + 1).toList()..shuffle(random);
  return [answer, ...close.take(count - 1)]..shuffle(random);
}

/// Les 10 questions du jeu « Combien ? » : un groupe d'objets s'affiche,
/// l'enfant touche le bon nombre parmi 2 (niveau 1), 3 ou 4 (niveau 3).
/// Niveaux : 1 = de 1 à 5, 2 = de 1 à 10, 3 = de 1 à 20.
List<GameQuestion> buildHowManyQuestions({
  required int level,
  required CountItem item,
  required CountingProfile profile,
  required GameStrings strings,
  required Random random,
}) {
  final max = countingMaxForLevel(level);
  final choiceCount = GameRules.choicesForLevel(level);
  final name = item.name(strings.language);
  final instruction = strings.get('counting.how_many.${item.textKey}', {
    'name': name,
  });
  return [
    for (final answer in drawNumbers(
      max: max,
      count: GameRules.questionsPerGame,
      random: random,
      rework: profile.toRework,
    ))
      GameQuestion(
        instruction: instruction,
        targetVisual: (_) =>
            ObjectTrain(count: answer, item: item, locomotive: true),
        choices: [
          for (final n in nearbyNumbers(
            answer: answer,
            count: choiceCount,
            max: max,
            random: random,
          ))
            GameChoice(id: '$n', label: strings.digits(n, profile)),
        ],
        answerId: '$answer',
      ),
  ];
}

/// Les 10 questions du jeu « Montre-moi » : la voix dit un nombre.
/// Niveaux 1 et 2 : l'enfant touche le groupe qui a ce nombre d'objets
/// (2 groupes de 1 à 5, puis 3 groupes de 1 à 10). Niveau 3 : il touche
/// le bon chiffre écrit parmi 4 (de 1 à 20) ; la consigne écrite ne
/// montre pas le chiffre, il faut l'écouter.
List<GameQuestion> buildShowMeQuestions({
  required int level,
  required CountItem item,
  required CountingProfile profile,
  required GameStrings strings,
  required Random random,
}) {
  final max = countingMaxForLevel(level);
  final choiceCount = GameRules.choicesForLevel(level);
  final digitsOnly = level >= 3;
  return [
    for (final answer in drawNumbers(
      max: max,
      count: GameRules.questionsPerGame,
      random: random,
      rework: profile.toRework,
    ))
      GameQuestion(
        instruction: digitsOnly
            ? strings.get('counting.touch_digit')
            : strings.get('counting.show_me', {
                'n': strings.digits(answer, profile),
              }),
        speech: strings.get(
          digitsOnly ? 'counting.touch_digit_say' : 'counting.show_me',
          {'n': strings.numberWord(answer)},
        ),
        choices: [
          for (final n in nearbyNumbers(
            answer: answer,
            count: choiceCount,
            max: max,
            random: random,
          ))
            digitsOnly
                ? GameChoice(id: '$n', label: strings.digits(n, profile))
                : GameChoice(
                    id: '$n',
                    label: strings.digits(n, profile),
                    visual: (_) => ObjectTrain(count: n, item: item),
                  ),
        ],
        answerId: '$answer',
      ),
  ];
}
