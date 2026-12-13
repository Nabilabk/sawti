import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/features/parent/limit_picker.dart';

/// Temps limite : durées proposées, ou « Autre durée » choisie par le
/// parent.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('« Autre durée » : 1 h 20', (tester) async {
    int? value = 30;
    await tester.pumpWidget(
      EasyLocalization(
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
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => LimitPicker(
                  value: value,
                  suggested: const [30, 60, 90, 120],
                  onChanged: (v) => setState(() => value = v),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 100; i++) {
      if (find.text('Autre durée').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('1 h 30'), findsOneWidget);

    await tester.tap(find.text('Autre durée'));
    await tester.pumpAndSettle();
    // Part de 30 min : + 1 heure, puis − 2 fois 5 minutes.
    await tester.tap(find.byTooltip('Plus').first);
    await tester.pump();
    await tester.tap(find.byTooltip('Moins').last);
    await tester.pump();
    await tester.tap(find.byTooltip('Moins').last);
    await tester.pump();
    expect(find.text('1 h 20'), findsOneWidget);
    await tester.tap(find.text('Choisir'));
    await tester.pumpAndSettle();

    expect(value, 80);
    expect(find.text('Autre durée · 1 h 20'), findsOneWidget);

    // « Aucun » enlève la limite.
    await tester.tap(find.text('Aucun'));
    await tester.pump();
    expect(value, isNull);
  });
}
