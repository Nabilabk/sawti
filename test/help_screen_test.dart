import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/app/parent_theme.dart';
import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/features/help/help_button.dart';
import 'package:autism_app/features/help/help_screen.dart';
import 'package:autism_app/features/help/help_topics.dart';
import 'package:autism_app/features/parent/auth_service.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// L'écran « Aide » et le bouton « ? » : toutes les questions traduites
/// en français et en arabe, sans débordement, à 100 % et à 150 %.
void main() {
  late SharedPreferences prefs;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    required String locale,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          userRoleProvider.overrideWith((ref) async => UserRole.parent),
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
              theme: ParentTheme.light,
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
              home: child,
            ),
          ),
        ),
      ),
    );
    // Attend le chargement des traductions (l'écran apparaît ensuite).
    for (var i = 0; i < 40; i++) {
      if (find.byType(Scaffold).evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Future<void> checkAllTopics(WidgetTester tester) async {
    for (final topic in HelpTopic.values) {
      final question = find.text(topic.question);
      await tester.scrollUntilVisible(question, 200);
      await tester.ensureVisible(question);
      await tester.pumpAndSettle();
      await tester.tap(question);
      await tester.pumpAndSettle();
      for (final step in topic.stepTexts) {
        // Une clé manquante s'afficherait telle quelle.
        expect(step.startsWith('help.'), isFalse, reason: step);
        // Deux sujets peuvent partager une étape (« Ouvrez l'onglet
        // « Compte » »).
        expect(find.text(step), findsWidgets);
      }
    }
  }

  // Un seul test par langue : les traductions chargées restent en cache,
  // et les recharger dans un autre test ne se termine pas.
  for (final locale in ['fr', 'ar']) {
    testWidgets('Aide et bouton « ? » ($locale), à 100 % et 150 %', (
      tester,
    ) async {
      for (final scale in [1.0, 1.5]) {
        await pump(
          tester,
          const HelpScreen(),
          locale: locale,
          textScale: scale,
        );
        expect(
          Directionality.of(tester.element(find.byType(HelpScreen))),
          locale == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(find.text('help.tourTile'.tr()), findsOneWidget);
        await checkAllTopics(tester);
        expect(tester.takeException(), isNull, reason: '$scale');
      }

      await pump(
        tester,
        Scaffold(
          appBar: AppBar(
            actions: const [
              HelpButton(
                topic: HelpTopic.homeCards,
                related: [HelpTopic.screenTime, HelpTopic.timeUp],
              ),
            ],
          ),
        ),
        locale: locale,
      );
      await tester.tap(find.byType(HelpButton));
      await tester.pumpAndSettle();
      for (final step in HelpTopic.homeCards.stepTexts) {
        expect(find.text(step), findsWidgets);
      }
      // Les questions liées sont là, repliées : on en déplie une.
      expect(find.text(HelpTopic.timeUp.question), findsOneWidget);
      await tester.tap(find.text(HelpTopic.screenTime.question));
      await tester.pumpAndSettle();
      expect(find.text(HelpTopic.screenTime.stepTexts.last), findsOneWidget);
      final allQuestions = find.text('help.allQuestions'.tr());
      await tester.ensureVisible(allQuestions);
      await tester.pumpAndSettle();
      await tester.tap(allQuestions);
      await tester.pumpAndSettle();
      expect(find.byType(HelpScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
