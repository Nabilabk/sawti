import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/pictogram_category.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/sentence_words.dart';
import 'package:autism_app/features/communication/change_word_sheet.dart';
import 'package:autism_app/features/communication/sentence_bar.dart';
import 'package:autism_app/features/communication/sentence_state.dart';
import 'package:autism_app/features/games/game_question.dart';
import 'package:autism_app/features/games/game_screen.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/features/games/image_word/image_word_game.dart';
import 'package:autism_app/features/games/sorting/sorting_game.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

GameStrings _strings(String language) => GameStrings(
  language,
  jsonDecode(
    File('assets/translations/$language/games.json').readAsStringSync(),
  ) as Map<String, dynamic>,
);

final _all = withSentenceWords(pictograms);
Pictogram _word(String id) => _all.firstWhere((p) => p.id == id);

/// Les images en ligne tournent sans fin en test : on avance le temps.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<SharedPreferences> _prefs() async {
  SharedPreferences.setMockInitialValues({
    'sensory_settings': jsonEncode({'sonActive': false}),
  });
  return SharedPreferences.getInstance();
}

void main() {
  // Pas de vraie voix en test.
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (call) async => 1,
        );
  });

  group('Changer un mot de la phrase', () {
    final sentence = [
      _word('mot_je'),
      _word('mot_mange'),
      _word('aliment_pomme'),
    ];

    test('une action est remplacée par une autre action', () {
      final choices = replacementsFor(sentence, 1, _all);
      expect(choices, isNotEmpty);
      expect(choices.every((w) => sentenceRoleOf(w) == roleVerb), isTrue);
      expect(choices.any((w) => w.id == 'mot_mange'), isFalse);
    });

    test('un aliment par un autre complément, une personne par une '
        'personne', () {
      final objects = replacementsFor(sentence, 2, _all);
      expect(objects.every((w) => sentenceRoleOf(w) == roleObject), isTrue);
      expect(objects.any((w) => w.id == 'aliment_banane'), isTrue);
      final people = replacementsFor(sentence, 0, _all);
      expect(people.every((w) => sentenceRoleOf(w) == roleSubject), isTrue);
      expect(people, isNotEmpty);
    });

    testWidgets('toucher un mot : le retirer ou le changer', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prefs = await _prefs();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          allPictogramsProvider.overrideWithValue(_all),
        ],
      );
      addTearDown(container.dispose);
      container.read(sentenceProvider.notifier).replace(sentence);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: SentenceBar(provider: sentenceProvider, language: 'fr'),
            ),
          ),
        ),
      );
      await tester.pump();

      // L'action « mange » devient une autre action.
      await tester.tap(find.text('mange'));
      await _settle(tester);
      final other = replacementsFor(sentence, 1, _all).first;
      await tester.tap(find.byKey(ValueKey('change_${other.id}')));
      await _settle(tester);
      final words = container.read(sentenceProvider);
      expect(words[1].id, other.id);
      expect(words.first.id, 'mot_je');

      // Retirer le premier mot.
      await tester.tap(find.text('je'));
      await _settle(tester);
      // Sans traductions dans ce test : la clé du texte.
      await tester.tap(find.text('communication.change.remove'));
      await _settle(tester);
      expect(container.read(sentenceProvider).first.id, isNot('mot_je'));
      // Fin des attentes (voix, images en ligne).
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 20));
    });
  });

  group('Image–mot', () {
    test('les mêmes images et catégories que « Parler »', () {
      final custom = PictogramCategory(
        id: 'c1',
        labelFr: 'Mes préférés',
        labelAr: 'المفضلة',
        pictogramIds: const ['manger', 'aliment_pomme', 'activite_ballon'],
        createdAt: DateTime(2026, 12, 1),
      );
      final groups = imageWordGroups(_all, [custom], 'fr');
      expect(groups.keys, containsAll(['besoins', 'aliments', 'c1']));
      expect(groups.values.every((list) => list.length >= 2), isTrue);
      // Les mots de grammaire de « Parler » (je, veux…) n'en font pas partie.
      expect(
        groups.values.expand((l) => l).any((p) => p.id == 'mot_veux'),
        isFalse,
      );

      final questions = buildImageWordQuestions(
        pool: _all,
        category: 'c1',
        words: groups['c1'],
        level: 2,
        strings: _strings('fr'),
        random: Random(1),
      );
      expect(questions, hasLength(10));
      expect(
        questions.every((q) => custom.pictogramIds.contains(q.answerId)),
        isTrue,
      );
    });
  });

  group('Couleurs et formes', () {
    test('8 formes et 6 couleurs, toutes nommées en FR et AR', () {
      expect(SortShape.values, hasLength(8));
      expect(SortColor.values, hasLength(6));
      for (final language in ['fr', 'ar']) {
        final strings = _strings(language);
        for (final s in SortShape.values) {
          expect(strings.get('sorting.shapes.${s.name}'), isNot(contains('.')));
        }
        for (final c in SortColor.values) {
          expect(strings.get('sorting.colors.${c.name}'), isNot(contains('.')));
        }
      }
    });

    test('niveau 3 : 4 formes différentes tirées parmi les 8', () {
      final seen = <SortShape>{};
      for (var seed = 0; seed < 30; seed++) {
        final round = buildSortingRound(level: 3, random: Random(seed));
        final shapes = round.baskets.map((b) => b.shape!).toSet();
        expect(shapes, hasLength(4));
        expect(round.items.every((i) => shapes.contains(i.shape)), isTrue);
        seen.addAll(shapes);
      }
      expect(seen, hasLength(8));
    });

    testWidgets('chaque forme se dessine', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Wrap(
            children: [
              for (final s in SortShape.values)
                SortShapeView(shape: s, color: Colors.red, size: 60),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Réponses', () {
    test('des félicitations variées, jamais deux fois la même de suite', () {
      final strings = _strings('fr');
      final random = Random(1);
      String? previous;
      final said = <String>{};
      for (var i = 0; i < 30; i++) {
        final praise = strings.praise(random, previous: previous);
        expect(praise, isNot(previous));
        said.add(praise);
        previous = praise;
      }
      expect(said.length, greaterThan(3));
      expect(_strings('ar').praise(Random(2)), isNotEmpty);
    });

    testWidgets('mauvaise réponse : « Essaie encore une fois ! »', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final prefs = await _prefs();
      final strings = _strings('fr');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            home: GameScreen(
              game: GameType.emotions,
              level: 1,
              strings: strings,
              questions: [
                for (var i = 0; i < 10; i++)
                  GameQuestion(
                    instruction: 'Montre-moi : content',
                    choices: const [
                      GameChoice(id: 'a', label: 'oui'),
                      GameChoice(id: 'b', label: 'non'),
                    ],
                    answerId: 'a',
                  ),
              ],
              onReplay: () {},
              onBack: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Essaie encore une fois !'), findsNothing);
      await tester.tap(find.text('non'));
      await tester.pump();
      expect(find.text('Essaie encore une fois !'), findsOneWidget);
      // Bonne réponse : le message disparaît.
      await tester.tap(find.text('oui'));
      await tester.pump();
      expect(find.text('Essaie encore une fois !'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    });
  });
}
