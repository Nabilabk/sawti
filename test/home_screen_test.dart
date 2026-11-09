import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:autism_app/app/theme.dart';
import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/features/home/home_screen.dart';

/// L'accueil enfant avec plusieurs enfants : la ligne de photos ne doit
/// pas déborder (bug « BOTTOM OVERFLOWED BY 9.0 PIXELS »).
void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  testWidgets('Plusieurs enfants : les photos ne débordent pas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Le français puis l'arabe dans le même test (les traductions restent
    // en cache d'un test à l'autre).
    for (final locale in ['fr', 'ar']) {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            childrenProvider.overrideWith(
              (ref) => Stream.value(const [
                Child(id: 'a', firstName: 'Aicha', age: 6, language: 'fr'),
                Child(id: 'x', firstName: 'Xow', age: 8, language: 'ar'),
                Child(id: 'm', firstName: 'Maryam', age: 5, language: 'fr'),
              ]),
            ),
          ],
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
                theme: AppTheme.light,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                home: const HomeScreen(),
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        if (find.byType(HomeScreen).evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      expect(find.text('Aicha'), findsOneWidget, reason: locale);
      expect(tester.takeException(), isNull, reason: locale);
    }
  });
}
