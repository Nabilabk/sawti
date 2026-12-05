import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/routines_data.dart';
import 'package:autism_app/data/seed/base_pictograms.dart';
import 'package:autism_app/data/seed/sequences.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/features/games/sequence/sequence_game.dart';
import 'package:autism_app/features/games/sequence/sequence_game_screen.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

GameStrings _strings(String language) => GameStrings(
  language,
  jsonDecode(
    File('assets/translations/$language/games.json').readAsStringSync(),
  ) as Map<String, dynamic>,
);

/// Une séquence avec des images de l'app (pas de réseau dans les tests).
SequenceRound _round(int count) => SequenceRound(
  nameFr: 'Matin',
  nameAr: 'الصباح',
  steps: basePictograms.take(count).toList(),
  tray: [for (var i = count - 1; i >= 0; i--) i],
);

Future<void> _pump(
  WidgetTester tester, {
  int count = 3,
  String language = 'fr',
  Size size = const Size(400, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        home: SequenceGameScreen(
          level: 1,
          rounds: [_round(count), _round(count)],
          strings: _strings(language),
          onReplay: () {},
          onBack: () {},
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Ferme l'écran et laisse finir les minuteries (voix, relecture).
Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 20));
}

Finder _slot(int i, [int round = 0]) =>
    find.byKey(ValueKey('slot_${round}_$i'));
Finder _tray(int i, [int round = 0]) =>
    find.byKey(ValueKey('tray_${round}_$i'));

void main() {
  group('Séquences de base', () {
    test("3, 4 puis 5 étapes, dans l'ordre, sans image en double", () {
      for (final seed in sequenceSeeds) {
        expect(seed.steps, hasLength(5), reason: seed.id);
        for (final count in [3, 4, 5]) {
          final steps = seed.pick(count);
          expect(steps, hasLength(count), reason: seed.id);
          final indexes = steps.map(seed.steps.indexOf).toList();
          expect(indexes, [...indexes]..sort(), reason: seed.id);
          expect(steps.map((s) => s.image).toSet(), hasLength(count));
        }
        for (final step in seed.steps) {
          expect(step.labelFr, isNotEmpty);
          expect(step.labelAr, isNotEmpty);
        }
      }
    });

    test('chaque niveau mélange vraiment les images', () {
      for (var level = 1; level <= 3; level++) {
        for (var seed = 0; seed < 30; seed++) {
          final rounds = buildSequenceRounds(
            level: level,
            random: Random(seed),
          );
          expect(rounds, hasLength(sequencesPerGame));
          expect(rounds.map((r) => r.nameFr).toSet(), hasLength(3));
          for (final round in rounds) {
            final sorted = [for (var i = 0; i < level + 2; i++) i];
            expect(round.steps, hasLength(level + 2));
            expect([...round.tray]..sort(), sorted);
            expect(round.tray, isNot(sorted));
          }
          expect(sequenceTotal(rounds), 3 * (level + 1));
        }
      }
    });
  });

  group("Routine de l'enfant", () {
    test('la routine du matin : les étapes gardent leur ordre', () {
      final routine = RoutineSequence.from(morningRoutine, basePictograms)!;
      for (var seed = 0; seed < 30; seed++) {
        for (final round in buildSequenceRounds(
          level: 3,
          random: Random(seed),
          routine: routine,
        )) {
          expect(round.isRoutine, isTrue);
          expect(round.steps, hasLength(5));
          final indexes = round.steps.map(routine.steps.indexOf).toList();
          expect(indexes, [...indexes]..sort());
        }
      }
    });

    test('images en double ou supprimées ignorées ; 3 étapes minimum', () {
      Routine routine(List<String> ids) => Routine(
        id: 'r',
        name: 'Soir',
        moment: 'soir',
        steps: [
          for (final id in ids)
            RoutineStep(pictogramId: id, durationMinutes: 5),
        ],
      );
      expect(
        RoutineSequence.from(
          routine(['manger', 'manger', 'boire', 'inconnu']),
          basePictograms,
        ),
        isNull,
      );
      final ok = RoutineSequence.from(
        routine(['manger', 'manger', 'boire', 'dormir']),
        basePictograms,
      )!;
      expect(ok.steps.map((p) => p.id), ['manger', 'boire', 'dormir']);
      // Routine plus courte que le niveau : toutes ses étapes.
      final rounds = buildSequenceRounds(
        level: 3,
        random: Random(1),
        routine: ok,
      );
      expect(rounds.first.steps, hasLength(3));
    });
  });

  test('le jeu est dans le menu « Jeux »', () {
    expect(GameType.menuGames, contains(GameType.sequence));
    expect(GameType.fromId('sequence'), GameType.sequence);
  });

  testWidgets("glisser : l'image revient d'une mauvaise case, se fixe dans la "
      'bonne', (tester) async {
    await _pump(tester);
    final home = tester.getCenter(_tray(0));
    Future<void> drag(int step, int slot) async {
      final from = tester.getCenter(_tray(step));
      await tester.timedDragFrom(
        from,
        tester.getCenter(_slot(slot)) - from,
        const Duration(milliseconds: 300),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
    }

    await drag(0, 2);
    expect(_tray(0), findsOneWidget);
    expect(tester.getCenter(_tray(0)), home);

    await drag(0, 0);
    expect(_tray(0), findsNothing);
    await _close(tester);
  });

  testWidgets("toucher l'image puis la case ; puis séquence suivante", (
    tester,
  ) async {
    await _pump(tester);
    for (var i = 0; i < 3; i++) {
      await tester.tap(_tray(i));
      await tester.pump();
      await tester.tap(_slot(i));
      await tester.pump();
      expect(_tray(i), findsNothing);
    }
    // Relecture, « Bravo », puis la deuxième séquence.
    for (var i = 0; i < 60 && _tray(0, 1).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(_tray(0, 1), findsOneWidget);
    await _close(tester);
  });

  testWidgets('arabe : la case 1 est à droite', (tester) async {
    await _pump(tester, language: 'ar');
    expect(
      tester.getCenter(_slot(0)).dx,
      greaterThan(tester.getCenter(_slot(1)).dx),
    );
    await _close(tester);
  });

  for (final size in const [
    Size(320, 640),
    Size(400, 800),
    Size(800, 380),
    Size(800, 1280),
    Size(1280, 800),
  ]) {
    testWidgets('5 images sans débordement en $size', (tester) async {
      await _pump(tester, count: 5, size: size);
      expect(tester.takeException(), isNull);
      for (var i = 0; i < 5; i++) {
        final rect = tester.getRect(_slot(i));
        expect(rect.width, greaterThanOrEqualTo(80));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(size.width));
      }
      await _close(tester);
    });
  }
}
