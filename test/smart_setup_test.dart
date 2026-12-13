import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/setup_answers.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/features/settings/settings_provider.dart';
import 'package:autism_app/features/setup/smart_setup_screen.dart';

/// Le questionnaire de réglages : 5 questions (l'âge vient de la fiche),
/// puis le récapitulatif modifiable.
void main() {
  const lina = Child(id: 'c1', firstName: 'Lina', age: 3, language: 'fr');
  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  test('L\'âge vient de la fiche', () {
    expect(AgeGroup.fromAge(3), AgeGroup.small);
    expect(AgeGroup.fromAge(9), AgeGroup.big);
  });

  for (final scale in [1.5]) {
    testWidgets('5 questions puis le récapitulatif ($scale)', (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          childrenProvider.overrideWith((ref) => Stream.value(const [lina])),
          selectedChildProvider.overrideWithValue(lina),
          childRepositoryProvider.overrideWithValue(null),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: EasyLocalization(
            supportedLocales: const [Locale('fr'), Locale('ar')],
            path: 'assets/translations',
            fallbackLocale: const Locale('fr'),
            startLocale: const Locale('fr'),
            saveLocale: false,
            useOnlyLangCode: true,
            assetLoader: const ModuleAssetLoader(),
            child: Builder(
              builder: (context) => MaterialApp(
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const SmartSetupScreen(childId: 'c1'),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 100; i++) {
        if (find.text('Est-ce que Lina parle ?').evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      // Pas de question sur l'âge : on commence par la parole.
      expect(find.text('Quel âge a Lina ?'), findsNothing);
      expect(find.text('Est-ce que Lina parle ?'), findsOneWidget);
      expect(find.text('1/5'), findsOneWidget);

      // « Suivant » passe à la question suivante sans rien toucher,
      // « Précédent » revient en arrière.
      await tester.tap(find.text('Suivant'));
      await tester.pumpAndSettle();
      expect(find.text('2/5'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Précédent'));
      await tester.pumpAndSettle();
      expect(find.text('1/5'), findsOneWidget);

      for (final answer in [
        'Pas encore', // parle
        'Pas encore', // lit
        'Oui, souvent', // sons
        'Non, ça va', // mouvements
        'C\'est difficile', // toucher
      ]) {
        await tester.scrollUntilVisible(
          find.text(answer),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text(answer));
        // La réponse reste cochée un instant, puis la question suivante.
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
      }

      expect(
        find.text('Voici ce que nous avons réglé pour Lina'),
        findsOneWidget,
      );
      expect(find.text('Âge de la fiche : 3 ans'), findsOneWidget);
      // Le bouton Valider reste visible en bas.
      expect(find.text('Valider ces réglages'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // « Modifier mes réponses » revient à la première question.
      await tester.tap(find.text('Modifier mes réponses'));
      await tester.pumpAndSettle();
      expect(find.text('1/5'), findsOneWidget);
    });
  }
}
