import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/core/widgets/app_logo.dart';
import 'package:autism_app/core/widgets/logo_shapes.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// Le logo animé : il se joue 2 fois à l'ouverture puis s'arrête, le
/// toucher le rejoue, et il reste fixe quand les animations sont coupées.
void main() {
  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  Future<void> pump(WidgetTester tester) async {
    await prefs.clear();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier).setAnimationsActives(true);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: UniqueKey(),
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
              home: const Scaffold(
                body: Center(child: AppLogo(size: 120, withName: true)),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 200; i++) {
      if (find.byType(AppLogo).evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  LogoPose currentPose(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(AppLogo),
        matching: find.byType(CustomPaint),
      ),
    );
    return (paint.painter! as LogoPainter).pose;
  }

  testWidgets('Se joue 2 fois puis reste au repos ; le toucher le rejoue', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Sawti'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: logoPeriodMs ~/ 8));
    expect(currentPose(tester).arm, isNot(0));

    // Après 2 cycles : immobile, pose de repos.
    await tester.pumpAndSettle();
    expect(identical(currentPose(tester), LogoPose.rest), isTrue);

    await tester.tap(
      find.descendant(
        of: find.byType(AppLogo),
        matching: find.byType(CustomPaint),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: logoPeriodMs ~/ 8));
    expect(currentPose(tester).arm, isNot(0));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Animations coupées : logo fixe', (tester) async {
    await prefs.clear();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier).setAnimationsActives(false);
    // Logo seul (sans le nom) : pas besoin des traductions.
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: Center(child: AppLogo(size: 120))),
      ),
    );
    await tester.pump(const Duration(milliseconds: logoPeriodMs ~/ 8));
    expect(identical(currentPose(tester), LogoPose.rest), isTrue);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
