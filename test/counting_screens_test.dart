import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/data/models/counting_profile.dart';
import 'package:autism_app/features/counting/basket_game_screen.dart';
import 'package:autism_app/features/counting/counting.dart';
import 'package:autism_app/features/counting/counting_games.dart';
import 'package:autism_app/features/counting/train_widgets.dart';
import 'package:autism_app/features/games/game_screen.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

GameStrings _strings(String language) => GameStrings(
  language,
  jsonDecode(
    File('assets/translations/$language/games.json').readAsStringSync(),
  ) as Map<String, dynamic>,
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(home: child),
    ),
  );
  await tester.pump();
}

/// L'espace « Compter » s'affiche sans débordement, sur téléphone et
/// tablette.
void main() {
  const item = CountItem.drawn('pomme');

  testWidgets('20 objets : bien espacés, jamais superposés, touchables', (
    tester,
  ) async {
    final touched = <int>[];
    await _pump(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            height: 240,
            child: ObjectGroup(count: 20, item: item, onTapItem: touched.add),
          ),
        ),
      ),
      size: const Size(400, 800),
    );

    final rects = [
      for (final element in find.byType(CountObjectView).evaluate())
        tester.getRect(find.byWidget(element.widget)),
    ];
    expect(rects, hasLength(20));
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        expect(rects[i].overlaps(rects[j]), isFalse);
      }
    }
    await tester.tap(find.byType(CountObjectView).at(7));
    expect(touched, [7]);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(400, 800), Size(1280, 800)]) {
    testWidgets('« Combien ? » et « Montre-moi » ($size)', (tester) async {
      for (final build in [buildHowManyQuestions, buildShowMeQuestions]) {
        final questions = build(
          level: 3,
          item: item,
          profile: const CountingProfile(),
          strings: _strings('fr'),
          random: Random(1),
        );
        await _pump(
          tester,
          GameScreen(
            key: UniqueKey(),
            game: GameType.howMany,
            level: 3,
            questions: questions,
            strings: _strings('fr'),
            onReplay: () {},
            onBack: () {},
          ),
          size: size,
        );
        expect(tester.takeException(), isNull);
      }
      // Niveau 2 : les choix sont des groupes d'objets.
      await _pump(
        tester,
        GameScreen(
          key: UniqueKey(),
          game: GameType.showMe,
          level: 2,
          questions: buildShowMeQuestions(
            level: 2,
            item: item,
            profile: const CountingProfile(),
            strings: _strings('fr'),
            random: Random(2),
          ),
          strings: _strings('fr'),
          onReplay: () {},
          onBack: () {},
        ),
        size: size,
      );
      expect(find.byType(ObjectTrain), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('« Remplis le wagon » : toucher ajoute et retire ($size)', (
      tester,
    ) async {
      await _pump(
        tester,
        Directionality(
          textDirection: TextDirection.rtl,
          child: BasketGameScreen(
            level: 1,
            strings: _strings('ar'),
            targets: const [2, 3, 1, 4, 5],
            onReplay: () {},
            onBack: () {},
          ),
        ),
        size: size,
      );
      // 2 demandés + 3 de plus dans la réserve.
      expect(find.byType(CountObjectView), findsNWidgets(5));
      await tester.tap(find.byType(CountObjectView).first);
      await tester.pump();
      expect(find.byType(CountObjectView), findsNWidgets(5));
      expect(find.text('ضع ٢ من التفاح في العربة'), findsNothing);
      expect(find.text('ضع 2 من التفاح في العربة'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
