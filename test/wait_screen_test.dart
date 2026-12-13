import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/core/widgets/visual_timer.dart';
import 'package:autism_app/features/calm/wait_screen.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// « J'attends » : en plus des durées proposées, « Autre durée » permet de
/// choisir le temps qu'on veut, qui reste ensuite proposé.
void main() {
  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  Future<void> pump(WidgetTester tester, String locale) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: EasyLocalization(
          supportedLocales: const [Locale('fr'), Locale('ar')],
          path: 'assets/translations',
          fallbackLocale: const Locale('fr'),
          startLocale: Locale(locale),
          saveLocale: false,
          useOnlyLangCode: true,
          assetLoader: const ModuleAssetLoader(),
          child: Builder(
            builder: (context) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              home: const WaitScreen(),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 40; i++) {
      if (find.byType(Scaffold).evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  testWidgets('Autre durée : 3 min 30 s, puis proposée à nouveau', (
    tester,
  ) async {
    await pump(tester, 'fr');
    await tester.tap(find.text('Autre durée'));
    await tester.pumpAndSettle();

    // Par défaut 3 min ; + deux fois sur les secondes = 3 min 30 s.
    final plus = find.byTooltip('Plus');
    await tester.tap(plus.last);
    await tester.tap(plus.last);
    await tester.pump();
    expect(find.text('3 min 30 s'), findsOneWidget);

    await tester.tap(find.text('Commencer'));
    await tester.pump();
    final timer = tester.widget<VisualTimer>(find.byType(VisualTimer));
    expect(timer.duration, const Duration(minutes: 3, seconds: 30));
    expect(prefs.getStringList(WaitScreen.customListKey), ['210']);
    expect(tester.takeException(), isNull);

    // Revenir au choix : la durée libre est proposée.
    await tester.tap(find.text('Arrêter'));
    await tester.pumpAndSettle();
    expect(find.text('3 min 30 s'), findsOneWidget);

    // Appui long : demande de confirmation ; « Annuler » ne change rien.
    await tester.ensureVisible(find.text('3 min 30 s'));
    await tester.pumpAndSettle();
    await tester.longPress(find.text('3 min 30 s'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer 3 min 30 s'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('3 min 30 s'), findsOneWidget);

    // « Supprimer des durées » : toucher la durée la retire.
    await tester.ensureVisible(find.text('Supprimer des durées'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer des durées'));
    await tester.pumpAndSettle();
    expect(find.text('Autre durée'), findsNothing);
    await tester.ensureVisible(find.text('3 min 30 s'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3 min 30 s'));
    await tester.pumpAndSettle();
    expect(find.text('3 min 30 s'), findsNothing);
    expect(find.byType(VisualTimer), findsNothing, reason: 'pas de départ');
    expect(prefs.getStringList(WaitScreen.customListKey), isEmpty);
    // Plus rien à supprimer : le bouton disparaît, « Autre durée » revient.
    expect(find.text('Supprimer des durées'), findsNothing);
    expect(find.text('Autre durée'), findsOneWidget);
  });

  testWidgets('Pas moins de 15 s', (tester) async {
    await pump(tester, 'ar');
    await tester.tap(find.text('مدة أخرى'));
    await tester.pumpAndSettle();
    final less = find.byTooltip('أقل');
    // 3 min → 0 min, puis les secondes jusqu'à 15 s.
    for (var i = 0; i < 3; i++) {
      await tester.tap(less.first);
    }
    for (var i = 0; i < 5; i++) {
      await tester.tap(less.last);
    }
    await tester.pump();
    expect(find.text('15 ثانية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
