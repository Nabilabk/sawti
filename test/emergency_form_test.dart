import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/data/repositories/emergency_repository.dart';
import 'package:autism_app/features/emergency/emergency_card_screen.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// Le formulaire parent : on coche, on écrit, on enregistre ; la fiche est
/// aussitôt gardée sur l'appareil (c'est elle que la carte de l'enfant
/// affiche, même sans Internet).
void main() {
  const lina = Child(id: 'c1', firstName: 'Lina', age: 7, language: 'fr');
  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('Remplir et enregistrer la fiche', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        selectedChildProvider.overrideWithValue(lina),
        // Pas de serveur dans le test : la fiche reste « en attente ».
        emergencyRepositoryProvider.overrideWithValue(null),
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
              home: const EmergencyCardScreen(),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 40; i++) {
      if (find.text('Enregistrer la fiche').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();

    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;

    // Comment l'aider : une case cochée.
    await tester.scrollUntilVisible(
      find.text('Parlez doucement, avec des phrases courtes'),
      200,
      scrollable: list,
    );
    // En haut de la liste (pas sous la barre « Enregistrer »).
    await tester.ensureVisible(
      find.text('Parlez doucement, avec des phrases courtes'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parlez doucement, avec des phrases courtes'));
    await tester.pump();
    expect(find.text('Modifications pas encore enregistrées'), findsOneWidget);

    // Qui appeler.
    await tester.scrollUntilVisible(
      find.widgetWithText(TextField, 'Téléphone'),
      200,
      scrollable: list,
    );
    await tester.enterText(find.widgetWithText(TextField, 'Nom'), 'Sara');
    await tester.enterText(
      find.widgetWithText(TextField, 'Téléphone'),
      '06 12 34 56 78',
    );

    // Santé.
    await tester.scrollUntilVisible(
      find.widgetWithText(TextField, 'Allergies'),
      200,
      scrollable: list,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Allergies'),
      'Arachides',
    );

    // Le bouton « Enregistrer » est toujours visible en bas.
    await tester.tap(find.text('Enregistrer la fiche'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Elle sera envoyée au retour'), findsOneWidget);
    expect(find.text('Modifications pas encore enregistrées'), findsNothing);

    final saved = container.read(emergencyLocalStoreProvider).read('c1');
    expect(saved, isNotNull);
    expect(saved!.help, ['calm_voice']);
    expect(saved.allergies, 'Arachides');
    expect(saved.filledContacts.single.name, 'Sara');
    expect(saved.updatedAt, isNotNull);

    // En haut : aide, contacts et santé sont remplis.
    await tester.drag(list, const Offset(0, 5000));
    await tester.pumpAndSettle();
    expect(find.text('Parties remplies : 3 / 5'), findsOneWidget);

    // La carte de l'enfant la voit tout de suite.
    final card = await container.read(emergencyCardProvider('c1').future);
    expect(card.isEmpty, isFalse);
    expect(tester.takeException(), isNull);
  });
}
