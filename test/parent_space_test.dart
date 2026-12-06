import 'dart:io';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:autism_app/app/theme.dart';
import 'package:autism_app/core/localization/module_asset_loader.dart';
import 'package:autism_app/core/widgets/offline_banner.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/parent.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/data/repositories/pictogram_repository.dart';
import 'package:autism_app/data/repositories/progress_repository.dart';
import 'package:autism_app/data/repositories/routine_repository.dart';
import 'package:autism_app/data/sync/sync_service.dart';
import 'package:autism_app/features/parent/auth_service.dart';
import 'package:autism_app/features/parent/parent_home_screen.dart';
import 'package:autism_app/features/parent/space/parent_space_widgets.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// Rendu de l'espace parent avec de fausses données : aucun débordement sur
/// petit téléphone, en arabe, ni sur tablette.
///
/// Captures d'écran (dans build/screenshots) :
///   set SAWTI_SCREENSHOTS=1 && flutter test test/parent_space_test.dart
void main() {
  final screenshots = Platform.environment['SAWTI_SCREENSHOTS'] == '1';

  late SharedPreferences prefs;

  setUpAll(() async {
    // Visite guidée déjà vue par le parent « p » : rien ne s'affiche
    // par-dessus les onglets.
    SharedPreferences.setMockInitialValues({'guided_tour_done_p': true});
    prefs = await SharedPreferences.getInstance();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    EasyLocalization.logger.enableBuildModes = [];
    await EasyLocalization.ensureInitialized();
    await _loadFonts();
  });

  const lina = Child(
    id: 'lina',
    firstName: 'Lina',
    age: 6,
    language: 'fr',
    parentId: 'p',
  );
  const adam = Child(
    id: 'adam',
    firstName: 'Adam',
    age: 9,
    language: 'ar',
    parentId: 'p',
  );
  const evening = Routine(
    id: 'soir',
    name: 'Routine du soir',
    moment: 'soir',
    reminder: '19:30',
    steps: [
      RoutineStep(pictogramId: 'se_laver', durationMinutes: 15),
      RoutineStep(pictogramId: 'se_brosser_les_dents', durationMinutes: 3),
      RoutineStep(pictogramId: 'dormir', durationMinutes: 10),
    ],
  );
  const morning = Routine(
    id: 'matin',
    name: 'Routine du matin',
    moment: 'matin',
    reminder: '07:30',
    steps: [
      RoutineStep(pictogramId: 'reveil', durationMinutes: 2),
      RoutineStep(pictogramId: 'petit_dejeuner', durationMinutes: 10),
      RoutineStep(pictogramId: 'se_brosser_les_dents', durationMinutes: 3),
      RoutineStep(pictogramId: 's_habiller', durationMinutes: 5),
      RoutineStep(pictogramId: 'cartable', durationMinutes: 5),
    ],
  );

  List<Progress> sampleProgress() {
    final now = DateTime.now();
    final monday = weekStart(now);
    Progress p(
      int day,
      int hour,
      String type,
      String name,
      int stars, {
      int score = 0,
      int seconds = 0,
    }) {
      return Progress(
        id: '$day-$hour-$name',
        type: type,
        name: name,
        score: score,
        stars: stars,
        date: DateTime(monday.year, monday.month, monday.day + day, hour),
        durationSeconds: seconds,
      );
    }

    final today = now.difference(monday).inDays;
    return [
      for (var day = 0; day <= today; day++) ...[
        p(day, 7, progressTypeRoutine, 'Routine du matin', 3, seconds: 540),
        if (day.isEven) p(day, 17, progressTypeGame, 'emotions', 2, score: 8),
        if (day % 3 == 0) p(day, 16, progressTypeGame, 'memoire', 1, score: 6),
      ],
      p(-3, 19, progressTypeRoutine, 'Routine du soir', 2, seconds: 1500),
      p(-4, 17, progressTypeGame, 'image_mot', 3, score: 9),
    ];
  }

  Future<void> pumpSpace(
    WidgetTester tester, {
    required Size size,
    String locale = 'fr',
    ParentTab tab = ParentTab.home,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final progress = sampleProgress();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          currentParentProvider.overrideWith(
            (ref) async => const Parent(
              id: 'p',
              name: 'Nabila',
              email: 'parent@exemple.dz',
            ),
          ),
          childrenProvider.overrideWith((ref) => Stream.value([adam, lina])),
          selectedChildIdProvider.overrideWith(_LinaSelected.new),
          routinesProvider.overrideWith(
            (ref) => Stream.value(const [morning, evening]),
          ),
          pictogramsProvider.overrideWith((ref) => Stream.value(pictograms)),
          progressProvider.overrideWith((ref) => Stream.value(progress)),
          childProgressProvider.overrideWith(
            (ref, key) => Stream.value(progress),
          ),
          routineStepsDoneProvider.overrideWith((ref, id) async => 3),
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
          pendingWritesProvider.overrideWith((ref) => Stream.value(0)),
          parentTabProvider.overrideWith(() => _FixedTab(tab)),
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
            builder: (context) => RepaintBoundary(
              key: _shotKey,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light,
                locale: context.locale,
                supportedLocales: context.supportedLocales,
                localizationsDelegates: context.localizationDelegates,
                home: const ParentSpace(child: ParentHomeScreen()),
              ),
            ),
          ),
        ),
      ),
    );
    // Attend le chargement des traductions (l'écran apparaît ensuite).
    for (var i = 0; i < 40; i++) {
      if (find.byType(ParentHomeScreen).evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    // Images des pictogrammes.
    final context = tester.element(find.byType(ParentHomeScreen));
    await tester.runAsync(() async {
      for (final p in pictograms) {
        await precacheImage(AssetImage(p.image), context);
      }
    });
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!screenshots) return;
    await tester.runAsync(() async {
      final boundary =
          tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/screenshots/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  const tall = Size(390, 1500);
  const smallPhone = Size(360, 740);

  // Un seul test par langue : Flutter garde en cache les traductions
  // chargées, et les recharger dans un autre test ne se termine pas.
  testWidgets('Français : chaque onglet, puis la tablette', (tester) async {
    for (final tab in ParentTab.values) {
      await pumpSpace(tester, size: screenshots ? tall : smallPhone, tab: tab);
      expect(tester.takeException(), isNull, reason: tab.name);
      expect(find.byType(NavigationBar), findsOneWidget);
      await shot(tester, 'phone_${tab.name}');
    }

    // L'accueil : salutation, routine du moment (3 étapes faites), actions.
    await pumpSpace(tester, size: tall);
    expect(find.text('Bonjour Nabila'), findsOneWidget);
    expect(find.text('Actions rapides'), findsOneWidget);
    // La routine affichée dépend de l'heure (matin, après-midi, soir).
    final current = routineForNow(const [morning, evening], DateTime.now())!;
    final done = 3.clamp(0, current.steps.length);
    expect(find.text('$done/${current.steps.length}'), findsWidgets);

    // Tablette : barre latérale au lieu de la barre du bas.
    await pumpSpace(tester, size: const Size(1024, 900));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
    await shot(tester, 'tablet_home');
  });

  testWidgets('Arabe : rendu sans débordement (de droite à gauche)', (
    tester,
  ) async {
    for (final tab in ParentTab.values) {
      await pumpSpace(tester, size: smallPhone, locale: 'ar', tab: tab);
      expect(tester.takeException(), isNull, reason: tab.name);
    }
  });
}

final _shotKey = GlobalKey();

class _LinaSelected extends SelectedChildId {
  @override
  String? build() => 'lina';
}

class _FixedTab extends ParentTabNotifier {
  _FixedTab(this.initial);

  final ParentTab initial;

  @override
  ParentTab build() => initial;
}

/// Charge les vraies polices (Inter, Plus Jakarta Sans, icônes Material)
/// pour que le rendu et les tailles de texte soient ceux de l'app.
Future<void> _loadFonts() async {
  Future<void> load(String family, List<String> assets) async {
    final loader = FontLoader(family);
    for (final asset in assets) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }

  await load('Inter', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/Inter-$w.ttf',
  ]);
  await load('PlusJakartaSans', [
    'assets/fonts/PlusJakartaSans-Bold.ttf',
    'assets/fonts/PlusJakartaSans-ExtraBold.ttf',
  ]);
  try {
    await load('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']);
  } catch (_) {
    // Icônes en carrés : sans effet sur les vérifications.
  }
}
