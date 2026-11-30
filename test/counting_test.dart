import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/counting_profile.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/week_stats.dart';
import 'package:autism_app/features/counting/basket_game_screen.dart';
import 'package:autism_app/features/counting/counting.dart';
import 'package:autism_app/features/counting/counting_games.dart';
import 'package:autism_app/features/counting/train_widgets.dart';
import 'package:autism_app/features/games/game_rules.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';

GameStrings _strings(String language) => GameStrings(
  language,
  jsonDecode(
    File('assets/translations/$language/games.json').readAsStringSync(),
  ) as Map<String, dynamic>,
);

/// Espace « Compter » : séries, chiffres, niveaux et questions des jeux.
void main() {
  group('Profil « Compter »', () {
    test('maîtrisé après 3 réussites de suite, raté = à retravailler', () {
      var profile = const CountingProfile();
      for (var game = 0; game < 2; game++) {
        profile = profile.copyWith(
          streaks: profile.streaksAfter(found: [4], missed: const []),
        );
      }
      expect(profile.learning, [4]);
      profile = profile.copyWith(
        streaks: profile.streaksAfter(found: [4, 7], missed: [7]),
      );
      expect(profile.mastered, [4]);
      // 7 trouvé une fois mais raté une autre fois dans la même partie.
      expect(profile.toRework, [7]);

      profile = profile.copyWith(
        streaks: profile.streaksAfter(found: const [], missed: [4]),
      );
      expect(profile.mastered, isEmpty);
      expect(profile.toRework, [4, 7]);
    });

    test('enregistré dans la fiche de l\'enfant (champ compter)', () {
      const child = Child(
        id: 'c',
        firstName: 'Lina',
        age: 6,
        language: 'ar',
        counting: CountingProfile(
          objects: 'pictoId',
          easternDigits: true,
          streaks: {3: 2, 12: 0},
        ),
      );
      final map = child.toMap();
      expect(map['compter'], {
        'objets': 'pictoId',
        'chiffres': 'orientaux',
        'series': {'3': 2, '12': 0},
      });
      final back = Child.fromMap('c', map).counting;
      expect(back.objects, 'pictoId');
      expect(back.usesPictogram, isTrue);
      expect(back.easternDigits, isTrue);
      expect(back.streaks, {3: 2, 12: 0});

      // Ancienne fiche sans champ : des pommes, chiffres occidentaux.
      final old = Child.fromMap('c', {'firstName': 'Sami'}).counting;
      expect(old.objects, 'pomme');
      expect(old.easternDigits, isFalse);
      expect(old.streaks, isEmpty);
    });
  });

  test('chiffres occidentaux ou arabes orientaux', () {
    expect(formatNumber(7), '7');
    expect(formatNumber(20, eastern: true), '٢٠');
    expect(formatNumber(13, eastern: true), '١٣');
    const eastern = CountingProfile(easternDigits: true);
    expect(_strings('ar').digits(4, eastern), '٤');
    // En français, toujours 1 2 3.
    expect(_strings('fr').digits(4, eastern), '4');
  });

  test('mascotte : animal, sinon avatar ou photo, sinon le chat', () {
    expect(CountingMascot.imageFor('lion', 'data:image/png;base64,AA'), (
      image: 'assets/avatars/lion.webp',
      photo: false,
    ));
    expect(CountingMascot.imageFor('https://x/a.jpg', ''), (
      image: 'https://x/a.jpg',
      photo: true,
    ));
    expect(CountingMascot.imageFor('', 'data:image/png;base64,AA'), (
      image: 'data:image/png;base64,AA',
      photo: true,
    ));
    expect(CountingMascot.imageFor('', ''), (
      image: 'assets/avatars/chat.webp',
      photo: false,
    ));
  });

  test('niveaux : 1 à 5, 1 à 10, 1 à 20', () {
    expect(countingMaxForLevel(1), 5);
    expect(countingMaxForLevel(2), 10);
    expect(countingMaxForLevel(3), 20);
  });

  group('Questions', () {
    const item = CountItem.drawn('pomme');
    const profile = CountingProfile();

    test('« Combien ? » : 10 questions, nombres du niveau, 2 à 4 choix', () {
      for (var level = 1; level <= 3; level++) {
        final questions = buildHowManyQuestions(
          level: level,
          item: item,
          profile: profile,
          strings: _strings('fr'),
          random: Random(level),
        );
        expect(questions, hasLength(GameRules.questionsPerGame));
        for (final q in questions) {
          final answer = int.parse(q.answerId);
          expect(answer, inInclusiveRange(1, countingMaxForLevel(level)));
          expect(q.choices, hasLength(level + 1));
          expect(q.choices.map((c) => c.id).toSet(), hasLength(level + 1));
          expect(q.targetVisual, isNotNull);
          expect(q.instruction, 'Combien de pommes ?');
          for (final c in q.choices) {
            expect(
              int.parse(c.id),
              inInclusiveRange(1, countingMaxForLevel(level)),
            );
          }
        }
      }
    });

    test('« Montre-moi » : groupes, puis chiffres écrits au niveau 3', () {
      final groups = buildShowMeQuestions(
        level: 2,
        item: item,
        profile: profile,
        strings: _strings('fr'),
        random: Random(1),
      );
      final first = groups.first;
      expect(first.choices.every((c) => c.visual != null), isTrue);
      expect(first.instruction, 'Montre-moi ${first.answerId}');

      final digits = buildShowMeQuestions(
        level: 3,
        item: item,
        profile: profile,
        strings: _strings('ar'),
        random: Random(2),
      );
      final q = digits.first;
      expect(q.choices.every((c) => c.visual == null), isTrue);
      expect(q.choices, hasLength(4));
      // La consigne écrite ne montre pas le nombre : il faut écouter.
      expect(q.instruction, isNot(contains(q.answerId)));
      expect(
        q.spoken,
        contains(_strings('ar').numberWord(int.parse(q.answerId))),
      );
    });

    test('les nombres à retravailler reviennent plus souvent', () {
      var reworked = 0;
      var other = 0;
      for (var seed = 0; seed < 40; seed++) {
        final numbers = drawNumbers(
          max: 5,
          count: 10,
          random: Random(seed),
          rework: const [3],
        );
        reworked += numbers.where((n) => n == 3).length;
        other += numbers.where((n) => n == 4).length;
      }
      expect(reworked, greaterThan(other * 2));
    });

    test('jamais le même nombre deux fois de suite', () {
      final numbers = drawNumbers(max: 5, count: 10, random: Random(3));
      for (var i = 1; i < numbers.length; i++) {
        expect(numbers[i], isNot(numbers[i - 1]));
      }
    });
  });

  test('« Remplis le wagon » : 5 manches, nombres du niveau', () {
    for (var level = 1; level <= 3; level++) {
      final targets = BasketGameScreen.drawTargets(
        level: level,
        random: Random(level),
      );
      expect(targets, hasLength(basketRounds));
      expect(
        targets.every((n) => n >= 1 && n <= basketMaxForLevel(level)),
        isTrue,
      );
    }
  });

  test('les jeux de compter ne sont pas dans le menu « Jeux »', () {
    expect(GameType.menuGames.any((g) => g.isCounting), isFalse);
    expect(GameType.countingGames.map((g) => g.id), [
      'combien',
      'montre_moi',
      'panier',
    ]);
  });

  test('une partie de compter compte comme un jeu, pas comme émotion', () {
    final week = DateTime(2026, 11, 23);
    final stats = WeekStats.fromProgress([
      Progress(
        id: '',
        type: progressTypeCounting,
        name: 'combien',
        score: 8,
        stars: 2,
        date: DateTime(2026, 11, 25, 10),
        level: 1,
        found: const ['3', '4'],
        missed: const ['5'],
      ),
    ], week);
    expect(stats.games, 1);
    expect(stats.levels['combien']?[1]?.played, 1);
    expect(stats.emotions, isEmpty);
  });

  test('toutes les phrases existent en français et en arabe', () {
    for (final language in ['fr', 'ar']) {
      final strings = _strings(language);
      for (var n = 0; n <= countingMax; n++) {
        expect(strings.numberWord(n), isNot(startsWith('counting.')));
      }
      for (final kind in [...CountingProfile.drawnObjects, CountItem.picto]) {
        for (final key in ['how_many', 'put', 'put_one']) {
          final text = strings.get('counting.$key.$kind');
          expect(
            text,
            isNot(startsWith('counting.')),
            reason: '$language $key',
          );
        }
      }
      for (final key in [
        'show_me',
        'touch_digit',
        'touch_digit_say',
        'touch_each',
        'total',
        'previous',
        'next',
        'basket_retry',
        'finished',
      ]) {
        expect(strings.get('counting.$key'), isNot('counting.$key'));
      }
      for (final game in GameType.countingGames) {
        expect(strings.get('titles.${game.id}'), isNot('titles.${game.id}'));
      }
    }
  });
}
