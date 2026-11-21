import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/app/parent_theme.dart';
import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/goal.dart';
import 'package:autism_app/data/models/mood.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/repositories/goals_repository.dart';
import 'package:autism_app/data/repositories/notes_repository.dart';
import 'package:autism_app/data/repositories/progress_repository.dart';
import 'package:autism_app/data/repositories/stats_repository.dart';
import 'package:autism_app/data/repositories/therapist_repository.dart';
import 'package:autism_app/features/parent/auth_service.dart';
import 'package:autism_app/features/therapist/therapist_child_screen.dart';
import 'package:autism_app/features/therapist/therapist_home_screen.dart';

const _child = Child(
  id: 'c',
  firstName: 'Aicha',
  age: 10,
  language: 'fr',
  parentId: 'p',
  avatar: 'chat',
);

Widget _app(String locale, Widget home) {
  final now = DateTime.now();
  return ProviderScope(
    overrides: [
      authStateProvider.overrideWith((ref) => Stream.value(null)),
      currentParentProvider.overrideWith((ref) async => null),
      therapistChildrenProvider.overrideWith(
        (ref) => Stream.value(const [_child]),
      ),
      childProgressProvider.overrideWith(
        (ref, key) => Stream.value([
          Progress(
            id: '1',
            type: progressTypeGame,
            name: 'emotions',
            score: 8,
            stars: 3,
            date: now,
          ),
        ]),
      ),
      unreadNotesCountProvider.overrideWith((ref, key) => 2),
      weekGoalsProvider.overrideWith(
        (ref, key) => Stream.value(const [
          Goal(
            id: 'g',
            type: goalTypeRoutine,
            target: 'Matin',
            count: 3,
            done: 1,
          ),
          Goal(id: 'h', type: goalTypeGame, target: '', count: 2, done: 2),
        ]),
      ),
      childMoodsProvider.overrideWith(
        (ref, key) => Stream.value([
          Mood(date: Mood.dateKey(now), mood: moodContent, time: now),
        ]),
      ),
      childRoutinesProvider.overrideWith(
        (ref, key) => Stream.value(const [
          Routine(
            id: 'r',
            name: 'Lever les mains',
            moment: 'matin',
            steps: [
              RoutineStep(pictogramId: 'toilettes', durationMinutes: 5),
              RoutineStep(pictogramId: 'manger', durationMinutes: 5),
            ],
          ),
        ]),
      ),
      childPictogramsProvider.overrideWith(
        (ref, key) => Stream.value(const []),
      ),
    ],
    child: EasyLocalization(
      supportedLocales: const [Locale('fr'), Locale('ar')],
      path: 'assets/translations',
      fallbackLocale: const Locale('fr'),
      startLocale: Locale(locale),
      useOnlyLangCode: true,
      saveLocale: false,
      assetLoader: const ModuleAssetLoader(),
      child: Builder(
        builder: (context) => MaterialApp(
          locale: context.locale,
          supportedLocales: context.supportedLocales,
          localizationsDelegates: context.localizationDelegates,
          theme: ParentTheme.light,
          home: home,
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  // Les deux écrans dans le même test : easy_localization garde en
  // mémoire un chargement qui ne se termine pas dans le test suivant.
  for (final locale in ['fr', 'ar']) {
    testWidgets('Écrans du thérapeute sur un petit téléphone ($locale)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final screen in const <Widget>[
        TherapistHomeScreen(),
        TherapistChildScreen(child: _child),
      ]) {
        await tester.pumpWidget(_app(locale, screen));
        // Attend la lecture des traductions.
        for (
          var i = 0;
          i < 20 && find.byType(Scaffold).evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)),
          );
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull, reason: '$screen');
        expect(find.text('Aicha'), findsWidgets, reason: '$screen');

        // Fait défiler jusqu'en bas : aucun débordement plus loin.
        await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$screen');
      }
    });
  }
}
