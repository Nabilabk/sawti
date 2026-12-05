import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/letters_profile.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/seed/letters.dart';
import '../counting/counting_games.dart';
import '../counting/train_widgets.dart';
import '../games/game_question.dart';
import '../games/game_rules.dart';
import '../games/game_strings.dart';

/// Les lettres maîtrisées ou à retravailler de l'enfant actif.
final lettersProfileProvider = Provider<LettersProfile>((ref) {
  return ref.watch(selectedChildProvider.select((child) => child?.letters)) ??
      const LettersProfile();
});

/// Les 10 lettres d'une partie parmi [letters], jamais la même deux fois de
/// suite. Celles de [rework] (ratées la dernière fois) reviennent plus
/// souvent.
List<String> drawLetters({
  required List<String> letters,
  required Random random,
  List<String> rework = const [],
}) {
  return drawWithoutRepeat(
    [
      for (final letter in letters)
        for (var i = 0; i < (rework.contains(letter) ? reworkWeight : 1); i++)
          letter,
    ],
    GameRules.questionsPerGame,
    random,
  );
}

/// [answer] et d'autres lettres, mélangées. Niveau 1 : 2 lettres bien
/// différentes ; niveau 2 : 3 au hasard ; niveau 3 : 4, avec celles qui se
/// ressemblent (b et d, ب et ت).
List<String> letterChoices({
  required String answer,
  required int level,
  required String language,
  required Random random,
}) {
  final others = [
    for (final seed in lettersOf(language))
      if (seed.letter != answer) seed.letter,
  ]..shuffle(random);
  int rank(String letter) => areSimilarLetters(letter, answer) ? 1 : 0;
  if (level <= 1) others.removeWhere((letter) => rank(letter) == 1);
  if (level >= GameRules.maxLevel) {
    others.sort((a, b) => rank(b).compareTo(rank(a)));
  }
  return [answer, ...others.take(GameRules.choicesForLevel(level) - 1)]
    ..shuffle(random);
}

GameChoice _choice(String letter) =>
    GameChoice(id: letter, label: letter, visual: (_) => LetterGlyph(letter));

/// Les 10 questions de « Trouve la lettre » : la voix dit une lettre,
/// l'enfant la touche. La consigne écrite ne montre pas la lettre.
List<GameQuestion> buildFindLetterQuestions({
  required int level,
  required LettersProfile profile,
  required GameStrings strings,
  required Random random,
}) {
  final language = strings.language;
  final seeds = {for (final seed in lettersOf(language)) seed.letter: seed};
  return [
    for (final letter in drawLetters(
      letters: seeds.keys.toList(),
      random: random,
      rework: profile.toRework,
    ))
      GameQuestion(
        instruction: strings.get('letters.find'),
        speech: strings.get('letters.find_say', {'name': seeds[letter]!.name}),
        choices: [
          for (final choice in letterChoices(
            answer: letter,
            level: level,
            language: language,
            random: random,
          ))
            _choice(choice),
        ],
        answerId: letter,
      ),
  ];
}

/// Les 10 questions de « Par quelle lettre commence… ? » : une image et son
/// mot dit par la voix, l'enfant touche la première lettre. Les mots : ceux
/// de l'alphabet, et les pictogrammes de l'enfant ([pictograms]).
List<GameQuestion> buildFirstLetterQuestions({
  required int level,
  required LettersProfile profile,
  required List<Pictogram> pictograms,
  required GameStrings strings,
  required Random random,
}) {
  final language = strings.language;
  final words = <String, List<({String word, String image})>>{
    for (final seed in lettersOf(language))
      seed.letter: [(word: seed.word(language), image: seed.image)],
  };
  for (final pictogram in pictograms) {
    final word = language == 'ar' ? pictogram.labelAr : pictogram.labelFr;
    final letter = firstLetterOf(word, language);
    if (letter == null || words[letter]!.any((w) => w.word == word)) continue;
    words[letter]!.add((word: word, image: pictogram.image));
  }
  return [
    for (final letter in drawLetters(
      letters: words.keys.toList(),
      random: random,
      rework: profile.toRework,
    ))
      () {
        final entry = words[letter]![random.nextInt(words[letter]!.length)];
        return GameQuestion(
          instruction: strings.get('letters.first'),
          speech: strings.get('letters.first_say', {'word': entry.word}),
          target: entry.image,
          choices: [
            for (final choice in letterChoices(
              answer: letter,
              level: level,
              language: language,
              random: random,
            ))
              _choice(choice),
          ],
          answerId: letter,
        );
      }(),
  ];
}

/// Une lettre (ou « A a ») aussi grande que la place le permet.
class LetterGlyph extends StatelessWidget {
  const LetterGlyph(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FittedBox(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 120,
            height: 1.35,
            fontWeight: FontWeight.w800,
            color: color ?? TrainColors.violetDeep,
          ),
        ),
      ),
    );
  }
}
