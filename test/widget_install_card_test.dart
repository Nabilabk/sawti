import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/features/parent/space/widget_install_card.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Lanceur sans ajout automatique : les étapes à la main', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    final prefs = await SharedPreferences.getInstance();
    // Le lanceur ne permet pas l'ajout direct (comme certains Huawei).
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('home_widget'),
      (call) async =>
          call.method == 'isRequestPinWidgetSupported' ? false : null,
    );
    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('fr'), Locale('ar')],
        path: 'assets/translations',
        assetLoader: const ModuleAssetLoader(),
        startLocale: const Locale('fr'),
        fallbackLocale: const Locale('fr'),
        child: ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const Scaffold(
                body: SingleChildScrollView(
                  child: WidgetInstallCard(force: true),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 20 && find.text('Masquer').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.text('Widget « Ma journée »'), findsOneWidget);

    await tester.tap(find.text("Ajouter à l'écran d'accueil"));
    await tester.pumpAndSettle();
    expect(find.text('Ajouter le widget'), findsOneWidget);
    expect(find.textContaining('pincement à deux doigts'), findsOneWidget);
    await tester.tap(find.text("J'ai compris"));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Masquer'));
    await tester.pumpAndSettle();
    expect(find.text('Widget « Ma journée »'), findsNothing);
    expect(prefs.getBool(WidgetInstallCard.hiddenKey), isTrue);
  });
}
