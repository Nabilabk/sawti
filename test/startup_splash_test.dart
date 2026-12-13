import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/widgets/app_logo.dart';
import 'package:autism_app/features/settings/settings_provider.dart';
import 'package:autism_app/features/splash/startup_splash.dart';

/// L'écran de démarrage animé : le logo fait coucou puis s'efface sur
/// l'app ; un toucher le passe ; rien quand les animations sont coupées.
void main() {
  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<void> pump(WidgetTester tester, {required bool animations}) async {
    await prefs.clear();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier).setAnimationsActives(animations);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: const Scaffold(body: Text('Accueil')),
          builder: (context, child) => StartupSplash(child: child!),
        ),
      ),
    );
  }

  testWidgets('Le logo animé puis l\'app', (tester) async {
    await pump(tester, animations: true);
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('Accueil'), findsOneWidget); // chargé derrière

    await tester.pump(StartupSplash.duration);
    await tester.pumpAndSettle();
    expect(find.byType(AppLogo), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Un toucher passe l\'écran de démarrage', (tester) async {
    await pump(tester, animations: true);
    await tester.tap(find.byType(AppLogo));
    await tester.pumpAndSettle();
    expect(find.byType(AppLogo), findsNothing);
    await tester.tap(find.text('Accueil'));
  });

  testWidgets('Animations coupées : pas d\'écran animé', (tester) async {
    await pump(tester, animations: false);
    expect(find.byType(AppLogo), findsNothing);
    expect(find.text('Accueil'), findsOneWidget);
  });
}
