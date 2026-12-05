import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/data/models/goal.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/sensory_settings.dart';
import 'package:autism_app/data/models/sentence.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/seed/sentences.dart';
import 'package:autism_app/data/sentence_words.dart';
import 'package:autism_app/features/communication/write_tab.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/features/games/sequence/sequence_game.dart';
import 'package:autism_app/features/games/sequence/sequence_game_screen.dart';
import 'package:autism_app/features/games/sequence/words_game.dart';
import 'package:autism_app/features/games/sounds/sounds_game.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

GameStrings _strings(String language) => GameStrings(
  language,
  jsonDecode(
    File('assets/translations/$language/games.json').readAsStringSync(),
  ) as Map<String, dynamic>,
);

final _available = withSentenceWords(pictograms);

void main() {
  group('Range les mots', () {
    test('les 20 phrases de base existent et ont 3 à 6 mots', () {
      final ids = {for (final p in _available) p.id};
      expect(baseSentences, hasLength(20));
      for (final sentence in baseSentences) {
        expect(ids.containsAll(sentence), isTrue, reason: '$sentence');
        expect(sentence.length, inInclusiveRange(3, 6));
      }
    });

    for (final language in ['fr', 'ar']) {
      test('3 phrases par niveau, mots du bon nombre ($language)', () {
        for (var level = 1; level <= 3; level++) {
          for (var seed = 0; seed < 20; seed++) {
            final rounds = buildWordRounds(
              level: level,
              language: language,
              available: _available,
              random: Random(seed),
            );
            expect(rounds, hasLength(wordRoundsPerGame));
            for (final round in rounds) {
              expect(wordCountFitsLevel(round.steps.length, level), isTrue);
              expect(round.words, hasLength(round.steps.length));
              expect(round.words!.every((w) => w.isNotEmpty), isTrue);
              expect(round.sentence, isNotEmpty);
              // Niveau 1 : le premier mot est déjà placé.
              expect(round.fixed, level == 1 ? 1 : 0);
              expect([...round.tray]..sort(), [
                for (var i = round.fixed; i < round.steps.length; i++) i,
              ]);
            }
          }
        }
      });
    }

    test("d'abord les phrases favorites et celles du parent", () {
      final favorite = Sentence.of([
        for (final id in ['mot_je', 'mot_bois', 'aliment_jus'])
          _available.firstWhere((p) => p.id == id),
      ], favorite: true);
      final rounds = buildWordRounds(
        level: 1,
        language: 'fr',
        available: _available,
        sentences: [favorite],
        random: Random(3),
      );
      expect(rounds.first.sentence, 'Je bois du jus.');
      expect(rounds.first.words, ['je', 'bois', 'du jus']);
      expect(rounds.first.roles, [roleSubject, roleVerb, roleObject]);
    });

    test('le score ne compte pas le premier mot placé', () {
      final rounds = buildWordRounds(
        level: 1,
        language: 'fr',
        available: _available,
        random: Random(1),
      );
      expect(sequenceTotal(rounds), 3);
    });
  });

  group('Jeu des sons', () {
    test('seuls les sons présents dans l’app sont joués', () {
      final sounds = availableSounds([
        'assets/sounds/game/chien.ogg',
        'assets/sounds/game/chat.wav',
        'assets/sounds/applause.wav',
        'assets/sounds/game/inconnu.ogg',
        'assets/sounds/rain.mp3',
      ]);
      expect(sounds.map((s) => s.seed.id), ['chien', 'chat', 'pluie']);
      expect(sounds.first.file, 'assets/sounds/game/chien.ogg');
    });

    test('10 questions, 2 à 4 images, une seule bonne', () {
      final sounds = availableSounds([
        for (final seed in soundSeeds) 'assets/sounds/game/${seed.id}.ogg',
      ]);
      for (var level = 1; level <= 3; level++) {
        final questions = buildSoundQuestions(
          level: level,
          sounds: sounds,
          strings: _strings('ar'),
          random: Random(level),
        );
        expect(questions, hasLength(10));
        for (final q in questions) {
          expect(q.choices, hasLength(level + 1));
          expect(q.choices.map((c) => c.id).toSet(), hasLength(level + 1));
          expect(q.targetSound, 'assets/sounds/game/${q.answerId}.ogg');
          expect(q.choices.every((c) => c.label!.isNotEmpty), isTrue);
        }
      }
    });

    test('moins de 4 sons : pas de partie', () {
      final sounds = availableSounds(['assets/sounds/game/chien.ogg']);
      expect(
        buildSoundQuestions(
          level: 1,
          sounds: sounds,
          strings: _strings('fr'),
          random: Random(1),
        ),
        isEmpty,
      );
    });

    test('chaque son a un nom en français et en arabe', () {
      for (final language in ['fr', 'ar']) {
        final strings = _strings(language);
        for (final seed in soundSeeds) {
          final name = strings.get('sounds.names.${seed.id}');
          expect(name, isNot(startsWith('sounds.')), reason: seed.id);
        }
      }
    });
  });

  group('Clavier « Écrire »', () {
    test('accents et hamza ne comptent pas', () {
      expect(normalizeWord('École', 'fr'), 'ecole');
      expect(normalizeWord('المدرسة', 'ar'), 'مدرسه');
      expect(normalizeWord('أسد', 'ar'), 'اسد');
    });

    test('3 pictogrammes qui commencent par les lettres tapées', () {
      final fr = suggestPictograms('MA', _available, 'fr');
      expect(fr, isNotEmpty);
      expect(fr.length, lessThanOrEqualTo(3));
      expect(
        fr.every((p) => normalizeWord(p.labelFr, 'fr').startsWith('ma')),
        isTrue,
      );
      expect(suggestPictograms('', _available, 'fr'), isEmpty);
      final ar = suggestPictograms('م', _available, 'ar');
      expect(ar, isNotEmpty);
    });

    test('masqué par défaut, gardé dans les réglages', () {
      expect(const SensorySettings().ongletEcrire, isFalse);
      final back = SensorySettings.fromMap(
        const SensorySettings().copyWith(ongletEcrire: true).toMap(),
      );
      expect(back.ongletEcrire, isTrue);
    });
  });

  group('Objectifs', () {
    Progress progress(String type, String name) => Progress(
      id: '',
      type: type,
      name: name,
      score: 8,
      stars: 2,
      date: DateTime(2026, 12, 3),
    );

    test('« Remets dans l’ordre » et « Lettres »', () {
      const sequence = Goal(
        id: 's',
        type: goalTypeSequence,
        target: '',
        count: 2,
      );
      expect(sequence.matches(progress(progressTypeGame, 'sequence')), isTrue);
      expect(sequence.matches(progress(progressTypeGame, 'memoire')), isFalse);

      const letters = Goal(
        id: 'l',
        type: goalTypeLetters,
        target: '',
        count: 2,
      );
      expect(
        letters.matches(progress(progressTypeLetters, 'trouve_lettre')),
        isTrue,
      );
      expect(letters.matches(progress(progressTypeGame, 'sequence')), isFalse);
    });

    test('« Range les mots » compte comme un jeu', () {
      const any = Goal(id: 'g', type: goalTypeGame, target: '', count: 2);
      expect(
        any.matches(progress(progressTypeSentenceGame, 'range_mots')),
        isTrue,
      );
      expect(GameType.words.progressType, progressTypeSentenceGame);
      expect(progress(progressTypeSentenceGame, 'range_mots').isGame, isTrue);
    });
  });

  testWidgets('Range les mots : deux mots pareils vont dans l’une ou l’autre '
      'case', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final word = pictograms.first;
    final other = pictograms[1];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp(
          home: SequenceGameScreen(
            game: GameType.words,
            level: 1,
            rounds: [
              SequenceRound(
                nameFr: '',
                nameAr: '',
                steps: [other, word, word],
                words: const ['a', 'b', 'b'],
                roles: const [roleSubject, roleVerb, roleVerb],
                sentence: 'A b b.',
                fixed: 1,
                tray: const [2, 1],
              ),
            ],
            strings: _strings('fr'),
            onReplay: () {},
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    // Le premier mot est déjà en place : pas dans le bas.
    expect(find.byKey(const ValueKey('tray_0_0')), findsNothing);
    // Le mot n° 2 (index 2) va dans la case 2 (index 1) : accepté.
    await tester.tap(find.byKey(const ValueKey('tray_0_2')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('slot_0_1')));
    await tester.pump();
    expect(find.byKey(const ValueKey('tray_0_2')), findsNothing);
    expect(find.text('b'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20));
  });
}
