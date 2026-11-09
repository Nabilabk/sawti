import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/data/repositories/progress_repository.dart';
import 'package:autism_app/features/progress/progress_screen.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  for (final (locale, title, total) in [
    ('fr', 'Progrès de Lina', '5 étoiles au total'),
    ('ar', 'تقدّم Lina', '5 نجمة في المجموع'),
  ]) {
    testWidgets("L'écran Progrès s'affiche sur un petit téléphone ($locale)", (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      final activities = [
        Progress(
          id: '1',
          type: progressTypeGame,
          name: 'emotions',
          score: 9,
          stars: 3,
          date: now,
        ),
        Progress(
          id: '2',
          type: progressTypeRoutine,
          name: 'Matin',
          score: 0,
          stars: 2,
          date: now.subtract(const Duration(hours: 2)),
          durationSeconds: 540,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            selectedChildProvider.overrideWithValue(
              const Child(
                id: 'c',
                firstName: 'Lina',
                age: 6,
                language: 'fr',
                parentId: 'p',
              ),
            ),
            childProgressProvider.overrideWith(
              (ref, key) => Stream.value(activities),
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
                home: const ProgressScreen(),
              ),
            ),
          ),
        ),
      );
      // Laisse le temps de lire les fichiers de traduction.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(StarsBarChart), findsOneWidget);
      expect(find.text(title), findsOneWidget);
      expect(find.text(total), findsOneWidget);

      // Semaine précédente, puis retour : le bouton « suivante » revient.
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
