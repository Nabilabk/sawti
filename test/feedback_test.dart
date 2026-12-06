import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/app/parent_theme.dart';
import 'package:autism_app/core/feedback_service.dart';
import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/core/tts_service.dart';
import 'package:autism_app/data/models/sensory_settings.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/features/settings/settings_provider.dart';
import 'package:autism_app/features/settings/settings_screen.dart';

/// Sons et retours personnalisables : les réglages (son de réussite,
/// phrase d'encouragement, vibration) et leur section dans l'écran des
/// réglages, en français et en arabe, à 100 % et 150 %.
void main() {
  group('Réglages des retours de réussite', () {
    test('valeurs par défaut : comme avant (applaudissements, Bravo)', () {
      const settings = SensorySettings();
      expect(settings.sonReussite, SonReussite.applaudissements);
      expect(settings.phraseReussite, PhraseReussite.bravo);
      expect(settings.vibration, isFalse);
    });

    test('ancienne fiche sans ces réglages : valeurs par défaut', () {
      final settings = SensorySettings.fromMap({'sonActive': true});
      expect(settings.sonReussite, SonReussite.applaudissements);
      expect(settings.phraseReussite, PhraseReussite.bravo);
      expect(settings.vibration, isFalse);
    });

    test('enregistrés puis relus à l’identique', () {
      const settings = SensorySettings(
        sonReussite: SonReussite.perso,
        phraseReussite: PhraseReussite.enregistree,
        vibration: true,
      );
      final back = SensorySettings.fromMap(settings.toMap());
      expect(back.sonReussite, SonReussite.perso);
      expect(back.phraseReussite, PhraseReussite.enregistree);
      expect(back.vibration, isTrue);
    });
  });

  group('Écran des réglages', () {
    late SharedPreferences prefs;

    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      EasyLocalization.logger.enableBuildModes = [];
      await EasyLocalization.ensureInitialized();
    });

    Future<ProviderContainer> pump(
      WidgetTester tester, {
      required String locale,
      double textScale = 1,
    }) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          selectedChildProvider.overrideWithValue(null),
          voiceAvailableProvider.overrideWith((ref, language) async => true),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: EasyLocalization(
            key: UniqueKey(),
            supportedLocales: const [Locale('fr'), Locale('ar')],
            path: 'assets/translations',
            fallbackLocale: const Locale('fr'),
            startLocale: Locale(locale),
            saveLocale: false,
            useOnlyLangCode: true,
            assetLoader: const ModuleAssetLoader(),
            child: Builder(
              builder: (context) => MaterialApp(
                theme: ParentTheme.light,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(textScale)),
                  child: child!,
                ),
                home: const SettingsScreen(),
              ),
            ),
          ),
        ),
      );
      // Attend le chargement des traductions.
      for (var i = 0; i < 40; i++) {
        if (find.byType(SettingsScreen).evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      return container;
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      final finder = find.text(text);
      await tester.scrollUntilVisible(finder, 200);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    // Un seul test par langue : les traductions chargées restent en cache.
    for (final locale in ['fr', 'ar']) {
      testWidgets('Retours de réussite ($locale), à 100 % et 150 %', (
        tester,
      ) async {
        for (final scale in [1.0, 1.5]) {
          final container = await pump(
            tester,
            locale: locale,
            textScale: scale,
          );
          expect(
            Directionality.of(tester.element(find.byType(SettingsScreen))),
            locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );

          await tapText(tester, 'settings.sound_bell'.tr());
          expect(
            container.read(settingsProvider).sonReussite,
            SonReussite.clochette,
          );

          // « Mon son » : la tuile pour importer un son court.
          await tapText(tester, 'settings.sound_custom'.tr());
          expect(
            container.read(settingsProvider).sonReussite,
            SonReussite.perso,
          );
          expect(find.text('settings.custom_sound_none'.tr()), findsOneWidget);
          expect(find.text('settings.import_file'.tr()), findsOneWidget);

          await tapText(tester, 'settings.phrase_recorded'.tr());
          expect(
            container.read(settingsProvider).phraseReussite,
            PhraseReussite.enregistree,
          );
          // Pas encore de phrase : l'enregistrer ou l'importer, et
          // « Bravo ! » en attendant.
          expect(find.text('settings.phrase_missing'.tr()), findsOneWidget);
          expect(find.text('settings.phrase_record'.tr()), findsOneWidget);
          expect(find.text('settings.import_file'.tr()), findsNWidgets(2));
          expect(container.read(phraseVoiceProvider).isEmpty, isTrue);

          await tapText(tester, 'settings.vibration'.tr());
          expect(container.read(settingsProvider).vibration, isTrue);
          final tryAll = find.text('settings.try_all'.tr());
          await tester.scrollUntilVisible(tryAll, 200);
          expect(tryAll, findsOneWidget);

          expect(tester.takeException(), isNull, reason: '$scale');
          // Retour aux valeurs par défaut pour l'échelle suivante.
          await prefs.clear();
        }
      });
    }
  });

  test('phrase dite : « Super ! » ou « Bravo ! » (phrase absente)', () {
    expect(
      FeedbackService.phraseText(PhraseReussite.superbe),
      'settings.phrase_super'.tr(),
    );
    expect(
      FeedbackService.phraseText(PhraseReussite.enregistree),
      'settings.phrase_bravo'.tr(),
    );
  });
}
