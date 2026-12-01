import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/letters_profile.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/week_stats.dart';
import 'package:autism_app/data/seed/base_pictograms.dart';
import 'package:autism_app/data/seed/letters.dart';
import 'package:autism_app/features/games/game_rules.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/features/letters/letters_games.dart';

GameStrings _strings(String language) => GameStrings(
  language,
  jsonDecode(
    File('assets/translations/$language/games.json').readAsStringSync(),
  ) as Map<String, dynamic>,
);

void main() {
  group('Alphabet', () {
    test('26 lettres en français, 28 en arabe, toutes différentes', () {
      expect(frenchLetters.map((l) => l.letter).toSet(), hasLength(26));
      expect(arabicLetters.map((l) => l.letter).toSet(), hasLength(28));
    });

    test('chaque mot commence par sa lettre', () {
      for (final language in ['fr', 'ar']) {
        for (final seed in lettersOf(language)) {
          expect(
            firstLetterOf(seed.word(language), language),
            seed.letter,
            reason: seed.word(language),
          );
          expect(seed.name, isNotEmpty);
        }
      }
    });

    test('formes arabes : و ne s\'attache pas à la lettre suivante', () {
      final ba = arabicLetters[1].arabicForms;
      expect(ba.initial, 'بـ');
      expect(ba.medial, 'ـبـ');
      expect(ba.end, 'ـب');
      final waw = arabicLetters
          .firstWhere((l) => l.letter == 'و')
          .arabicForms;
      expect(waw.initial, 'و');
      expect(waw.medial, 'ـو');
      expect(
        arabicLetters.where((l) => !l.joinsNext).map((l) => l.letter),
        ['أ', 'د', 'ذ', 'ر', 'ز', 'و'],
      );
    });

    test('première lettre : accents, articles et phrases', () {
      expect(firstLetterOf('école', 'fr'), 'E');
      expect(firstLetterOf("j'ai mal", 'fr'), isNull);
      expect(firstLetterOf('petit déjeuner', 'fr'), isNull);
      expect(firstLetterOf('', 'fr'), isNull);
      expect(firstLetterOf('إبرة', 'ar'), 'أ');
      expect(firstLetterOf('المدرسة', 'ar'), isNull);
    });
  });

  group('Progrès des lettres', () {
    test('maîtrisée après 3 réussites de suite, ratée : à retravailler', () {
      var profile = const LettersProfile();
      for (var i = 0; i < 3; i++) {
        profile = LettersProfile(
          streaks: profile.streaksAfter(found: ['B'], missed: const []),
        );
      }
      profile = LettersProfile(
        streaks: profile.streaksAfter(found: ['A', 'ب', 'C'], missed: ['C']),
      );
      expect(profile.mastered, ['B']);
      expect(profile.learning, ['A', 'ب']);
      expect(profile.toRework, ['C']);
    });

    test('gardés sur la fiche de l\'enfant', () {
      const child = Child(
        id: 'c',
        firstName: 'Lina',
        age: 6,
        language: 'ar',
        letters: LettersProfile(streaks: {'ب': 3, 'A': 0}),
      );
      final back = Child.fromMap('c', child.toMap()).letters;
      expect(back.streaks, {'ب': 3, 'A': 0});
      expect(Child.fromMap('c', {}).letters.streaks, isEmpty);
    });

    test('une partie de lettres compte comme un jeu, pas comme émotion', () {
      final stats = WeekStats.fromProgress([
        Progress(
          id: '',
          type: progressTypeLetters,
          name: GameType.findLetter.id,
          score: 8,
          stars: 2,
          date: DateTime(2026, 12, 2, 10),
          level: 1,
          found: const ['A'],
          missed: const ['B'],
        ),
      ], DateTime(2026, 11, 30));
      expect(stats.games, 1);
      expect(stats.levels[GameType.findLetter.id]![1]!.played, 1);
      expect(stats.emotions, isEmpty);
    });
  });

  group('Jeux', () {
    test('les jeux de lettres ne sont pas dans le menu « Jeux »', () {
      expect(GameType.menuGames.any((g) => g.isLetters), isFalse);
      expect(GameType.lettersGames, [
        GameType.findLetter,
        GameType.firstLetter,
      ]);
    });

    for (final language in ['fr', 'ar']) {
      test('10 questions, 2 à 4 choix, réponse cachée ($language)', () {
        final strings = _strings(language);
        for (var level = 1; level <= 3; level++) {
          for (var seed = 0; seed < 20; seed++) {
            final find = buildFindLetterQuestions(
              level: level,
              profile: const LettersProfile(),
              strings: strings,
              random: Random(seed),
            );
            final first = buildFirstLetterQuestions(
              level: level,
              profile: const LettersProfile(),
              pictograms: basePictograms,
              strings: strings,
              random: Random(seed),
            );
            for (final questions in [find, first]) {
              expect(questions, hasLength(GameRules.questionsPerGame));
              for (final q in questions) {
                expect(q.choices, hasLength(level + 1));
                expect(
                  q.choices.map((c) => c.id).toSet(),
                  hasLength(level + 1),
                );
                if (level == 1) {
                  expect(
                    areSimilarLetters(q.choices[0].id, q.choices[1].id),
                    isFalse,
                  );
                }
              }
            }
            expect(find.every((q) => q.target == null), isTrue);
            expect(first.every((q) => q.target != null), isTrue);
            expect(find.first.instruction, isNot(find.first.spoken));
          }
        }
      });
    }

    test('niveau 3 : les lettres qui se ressemblent ensemble', () {
      final choices = letterChoices(
        answer: 'B',
        level: 3,
        language: 'fr',
        random: Random(1),
      );
      expect(choices.toSet(), {'B', 'D', 'P', 'Q'});
    });

    test('les lettres à retravailler reviennent plus souvent', () {
      var rework = 0;
      var other = 0;
      for (var seed = 0; seed < 200; seed++) {
        final drawn = drawLetters(
          letters: [for (final l in frenchLetters) l.letter],
          random: Random(seed),
          rework: const ['K'],
        );
        rework += drawn.where((l) => l == 'K').length;
        other += drawn.where((l) => l == 'M').length;
      }
      expect(rework, greaterThan(other * 1.8));
    });
  });
}
