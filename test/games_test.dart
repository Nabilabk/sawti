import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/seed/base_pictograms.dart';
import 'package:autism_app/features/games/emotions/emotions_game.dart';
import 'package:autism_app/features/games/game_progress_store.dart';
import 'package:autism_app/features/games/game_rules.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/features/games/image_word/image_word_game.dart';
import 'package:autism_app/features/games/memory/memory_game_screen.dart';
import 'package:autism_app/features/games/sorting/sorting_game.dart';

/// Textes de test : renvoie la clé et ses arguments.
const strings = GameStrings('fr', {
  'emotions': {
    'show_me': 'Montre-moi : {name}',
    'names': {'content': 'content'},
  },
  'image_word': {'touch': 'Touche : {word}'},
});

void main() {
  group('Règles', () {
    test('niveau 1 = 2 choix, 2 = 3 choix, 3 = 4 choix', () {
      expect(GameRules.choicesForLevel(1), 2);
      expect(GameRules.choicesForLevel(2), 3);
      expect(GameRules.choicesForLevel(3), 4);
    });

    test('1 à 3 étoiles selon le score', () {
      expect(GameRules.starsForScore(0), 1);
      expect(GameRules.starsForScore(5), 1);
      expect(GameRules.starsForScore(6), 2);
      expect(GameRules.starsForScore(9), 3);
      expect(GameRules.starsForScore(10), 3);
    });

    test('niveau suivant débloqué à partir de 8/10', () {
      expect(GameRules.unlocksNext(7), isFalse);
      expect(GameRules.unlocksNext(8), isTrue);
    });

    test('jamais deux fois de suite le même élément', () {
      for (var seed = 0; seed < 50; seed++) {
        final list = drawWithoutRepeat([1, 2, 3], 10, Random(seed));
        expect(list, hasLength(10));
        for (var i = 1; i < list.length; i++) {
          expect(list[i], isNot(list[i - 1]));
        }
      }
    });
  });

  test('textes : clé imbriquée et arguments', () {
    expect(
      strings.get('emotions.show_me', {'name': 'triste'}),
      'Montre-moi : triste',
    );
    expect(strings.get('inconnu.cle'), 'inconnu.cle');
  });

  group('Jeu des émotions', () {
    test('10 questions, choix selon le niveau, bonne réponse présente', () {
      for (var level = 1; level <= 3; level++) {
        final questions = buildEmotionQuestions(
          level: level,
          strings: strings,
          random: Random(level),
        );
        expect(questions, hasLength(GameRules.questionsPerGame));
        for (final q in questions) {
          expect(q.choices, hasLength(GameRules.choicesForLevel(level)));
          expect(
            q.choices.map((c) => c.id).toSet(),
            hasLength(q.choices.length),
          );
          expect(q.choices.any((c) => c.id == q.answerId), isTrue);
        }
      }
    });

    test('niveaux 1–2 : « Montre-moi » sans répétition de suite', () {
      final questions = buildEmotionQuestions(
        level: 1,
        strings: strings,
        random: Random(3),
      );
      for (var i = 1; i < questions.length; i++) {
        expect(questions[i].answerId, isNot(questions[i - 1].answerId));
      }
      expect(questions.every((q) => q.target == null), isTrue);
    });

    test('niveau 3 : une image de scène par question', () {
      final questions = buildEmotionQuestions(
        level: 3,
        strings: strings,
        random: Random(1),
      );
      expect(questions.every((q) => q.target != null), isTrue);
    });

    test('10 émotions, 2 ou 3 situations chacune, toutes traduites', () {
      final strings = GameStrings(
        'fr',
        jsonDecode(File('assets/translations/fr/games.json').readAsStringSync())
            as Map<String, dynamic>,
      );
      expect(emotions, hasLength(10));
      for (final emotion in emotions) {
        expect(
          emotionSituations.where((s) => s.emotionId == emotion.id).length,
          inInclusiveRange(2, 3),
          reason: emotion.id,
        );
        expect(
          strings.get('emotions.names.${emotion.id}'),
          isNot(startsWith('emotions.')),
        );
      }
      for (final situation in emotionSituations) {
        expect(
          strings.get('emotions.situations.${situation.id}'),
          isNot(startsWith('emotions.')),
        );
      }
    });

    test('niveau 1 : seulement les 6 émotions les plus simples', () {
      final simple = {for (final e in emotions.take(6)) e.id};
      final questions = buildEmotionQuestions(
        level: 1,
        strings: strings,
        random: Random(4),
      );
      for (final q in questions) {
        expect(simple.containsAll(q.choices.map((c) => c.id)), isTrue);
      }
    });
  });

  group('Jeu image–mot', () {
    test('les mots viennent de la catégorie choisie', () {
      final questions = buildImageWordQuestions(
        pool: basePictograms,
        category: 'besoins',
        level: 2,
        strings: strings,
        random: Random(2),
      );
      expect(questions, hasLength(10));
      final besoins = {
        for (final p in basePictograms)
          if (p.category == 'besoins') p.id,
      };
      expect(questions.every((q) => besoins.contains(q.answerId)), isTrue);
      expect(questions.every((q) => q.choices.length == 3), isTrue);
      expect(questions.every((q) => q.choices.first.image != null), isTrue);
    });

    test('petite catégorie : les autres choix viennent d\'ailleurs', () {
      final questions = buildImageWordQuestions(
        pool: basePictograms,
        category: 'personnes',
        level: 3,
        strings: strings,
        random: Random(4),
      );
      expect(questions.every((q) => q.choices.length == 4), isTrue);
    });

    test('niveau 3 : image affichée et mots écrits', () {
      final questions = buildImageWordQuestions(
        pool: basePictograms,
        category: 'routine',
        level: 3,
        strings: strings,
        random: Random(5),
      );
      for (final q in questions) {
        expect(q.target, isNotNull);
        expect(
          q.choices.every((c) => c.label != null && c.image == null),
          isTrue,
        );
      }
    });

    test('les photos du parent sont incluses', () {
      const photo = Pictogram(
        id: 'mamie',
        labelFr: 'mamie',
        labelAr: 'جدة',
        image: 'data:image/jpeg;base64,AAAA',
        category: 'personnes',
      );
      final ids = <String>{};
      for (var seed = 0; seed < 10; seed++) {
        ids.addAll(
          buildImageWordQuestions(
            pool: [...basePictograms, photo],
            category: 'personnes',
            level: 1,
            strings: strings,
            random: Random(seed),
          ).map((q) => q.answerId),
        );
      }
      expect(ids, contains('mamie'));
    });

    test('les mots ratés reviennent plus souvent', () {
      var missedCount = 0;
      var otherCount = 0;
      for (var seed = 0; seed < 100; seed++) {
        final questions = buildImageWordQuestions(
          pool: basePictograms,
          category: 'besoins',
          level: 1,
          strings: strings,
          random: Random(seed),
          missed: const ['eau'],
        );
        missedCount += questions.where((q) => q.answerId == 'eau').length;
        otherCount += questions.where((q) => q.answerId == 'boire').length;
      }
      expect(missedCount, greaterThan(otherCount * 2));
    });

    test('la voix du parent est utilisée pour dire le mot', () {
      final withVoice = [
        for (final p in basePictograms)
          if (p.category == 'lieux')
            Pictogram(
              id: p.id,
              labelFr: p.labelFr,
              labelAr: p.labelAr,
              image: p.image,
              category: p.category,
              audioUrl: 'data:audio/mp4;base64,AAAA',
            )
          else
            p,
      ];
      final questions = buildImageWordQuestions(
        pool: withVoice,
        category: 'lieux',
        level: 1,
        strings: strings,
        random: Random(1),
      );
      expect(questions.every((q) => q.targetVoice != null), isTrue);
    });
  });

  test('Mémoire : 4, 6 puis 8 cartes, chaque image en double', () {
    for (var level = 1; level <= 3; level++) {
      final cards = buildMemoryCards(
        pool: basePictograms,
        level: level,
        random: Random(level),
      );
      expect(cards, hasLength(2 + 2 * level));
      final counts = <String, int>{};
      for (final card in cards) {
        counts[card.pictogram.id] = (counts[card.pictogram.id] ?? 0) + 1;
      }
      expect(counts.values.every((count) => count == 2), isTrue);
    }
    expect(memoryScore(0), 10);
    expect(memoryScore(3), 7);
    expect(memoryScore(20), 0);
  });

  group('Tri', () {
    test('niveaux 1–2 : paniers de couleur ; niveau 3 : de forme', () {
      final level1 = buildSortingRound(level: 1, random: Random(1));
      final level2 = buildSortingRound(level: 2, random: Random(1));
      final level3 = buildSortingRound(level: 3, random: Random(1));
      expect(level1.baskets, hasLength(2));
      expect(level2.baskets, hasLength(3));
      expect(level3.baskets, hasLength(4));
      expect(level1.byShape, isFalse);
      expect(level3.byShape, isTrue);
      for (final round in [level1, level2, level3]) {
        expect(round.items, hasLength(10));
        for (final item in round.items) {
          expect(round.baskets.where((b) => b.accepts(item)), hasLength(1));
        }
      }
    });
  });

  group('Niveaux et mots ratés par enfant', () {
    late GameProgressStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = GameProgressStore(await SharedPreferences.getInstance());
    });

    test('niveau 1 au départ, débloqué après 8/10', () async {
      expect(store.level('a', GameType.emotions), 1);
      expect(
        await store.saveResult(
          'a',
          GameType.emotions,
          playedLevel: 1,
          score: 7,
        ),
        isFalse,
      );
      expect(
        await store.saveResult(
          'a',
          GameType.emotions,
          playedLevel: 1,
          score: 8,
        ),
        isTrue,
      );
      expect(store.level('a', GameType.emotions), 2);
      // Un autre enfant, un autre jeu : pas touchés.
      expect(store.level('b', GameType.emotions), 1);
      expect(store.level('a', GameType.memory), 1);
    });

    test('rejouer un niveau plus bas ne débloque rien', () async {
      await store.saveResult('a', GameType.sorting, playedLevel: 1, score: 10);
      expect(
        await store.saveResult(
          'a',
          GameType.sorting,
          playedLevel: 1,
          score: 10,
        ),
        isFalse,
      );
      expect(store.level('a', GameType.sorting), 2);
    });

    test('jamais plus de 3 niveaux', () async {
      for (var i = 0; i < 5; i++) {
        await store.saveResult(
          'a',
          GameType.memory,
          playedLevel: store.level('a', GameType.memory),
          score: 10,
        );
      }
      expect(store.level('a', GameType.memory), 3);
    });

    test('le niveau de la fiche enfant survit à un appareil vide', () async {
      // Stockage local vide (app réinstallée, nouveau navigateur) : le
      // niveau vient de la fiche de l'enfant dans Firestore.
      final withLevels = GameProgressStore(
        await SharedPreferences.getInstance(),
        child: const Child(
          id: 'a',
          firstName: 'Mango',
          age: 4,
          language: 'ar',
          gameLevels: {'emotions': 3, 'tri': 2},
        ),
      );
      expect(withLevels.level('a', GameType.emotions), 3);
      expect(withLevels.level('a', GameType.sorting), 2);
      expect(withLevels.level('a', GameType.memory), 1);
    });

    test('niveauxJeux relu depuis Firestore', () {
      final child = Child.fromMap('a', {
        'firstName': 'Mango',
        'niveauxJeux': {'memoire': 2},
      });
      expect(child.gameLevels, {'memoire': 2});
      expect(child.toMap()['niveauxJeux'], {'memoire': 2});
    });

    test('mots ratés ajoutés, mots trouvés retirés', () async {
      await store.saveWordResults('a', missed: {'eau', 'pain'}, found: {});
      await store.saveWordResults('a', missed: {'lit'}, found: {'eau'});
      expect(store.missedWords('a'), containsAll(['lit', 'pain']));
      expect(store.missedWords('a'), isNot(contains('eau')));
      expect(store.missedWords('b'), isEmpty);
    });
  });
}
