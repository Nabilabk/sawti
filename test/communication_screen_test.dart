import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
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
import 'package:autism_app/data/models/agenda_event.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/choice_board.dart';
import 'package:autism_app/data/models/letters_profile.dart';
import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/pictogram_category.dart';
import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/models/sentence.dart';
import 'package:autism_app/data/models/story.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/repositories/category_repository.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/data/repositories/choice_board_repository.dart';
import 'package:autism_app/data/repositories/event_repository.dart';
import 'package:autism_app/data/repositories/pictogram_repository.dart';
import 'package:autism_app/data/repositories/progress_repository.dart';
import 'package:autism_app/data/repositories/routine_repository.dart';
import 'package:autism_app/data/repositories/sentence_repository.dart';
import 'package:autism_app/data/repositories/story_repository.dart';
import 'package:autism_app/data/routines_data.dart';
import 'package:autism_app/data/seed/stories.dart';
import 'package:autism_app/data/sentence_words.dart';
import 'package:autism_app/features/agenda/my_week_screen.dart';
import 'package:autism_app/features/boards/boards_screen.dart';
import 'package:autism_app/features/boards/choice_screen.dart';
import 'package:autism_app/features/boards/first_then_screen.dart';
import 'package:autism_app/features/boards/pictogram_picker.dart';
import 'package:autism_app/features/boards/train_page.dart';
import 'package:autism_app/features/communication/communication_screen.dart';
import 'package:autism_app/features/communication/sentence_state.dart';
import 'package:autism_app/features/games/emotions/emotions_game.dart';
import 'package:autism_app/features/games/image_word/image_word_game.dart';
import 'package:autism_app/features/games/game_finish.dart';
import 'package:autism_app/features/games/game_play_screen.dart';
import 'package:autism_app/features/games/game_screen.dart';
import 'package:autism_app/features/games/game_strings.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/features/games/games_menu_screen.dart';
import 'package:autism_app/features/games/memory/memory_game_screen.dart';
import 'package:autism_app/features/games/sequence/sequence_game.dart';
import 'package:autism_app/features/games/sequence/sequence_game_screen.dart';
import 'package:autism_app/features/games/sequence/sequence_picker.dart';
import 'package:autism_app/features/games/sorting/sorting_game.dart';
import 'package:autism_app/features/games/sorting/sorting_game_screen.dart';
import 'package:autism_app/features/games/widgets/game_widgets.dart';
import 'package:autism_app/features/home/home_screen.dart';
import 'package:autism_app/features/letters/letters_discover_screen.dart';
import 'package:autism_app/features/letters/letters_games.dart';
import 'package:autism_app/features/letters/letters_space_screen.dart';
import 'package:autism_app/features/letters/trace_screen.dart';
import 'package:autism_app/features/communication/write_tab.dart';
import 'package:autism_app/features/games/sequence/words_game.dart';
import 'package:autism_app/features/games/sounds/sounds_game.dart';
import 'package:autism_app/features/games/mirror/mirror_game_screen.dart';
import 'package:autism_app/features/games/mirror/mirror_face.dart';
import 'package:autism_app/features/games/music/music_data.dart';
import 'package:autism_app/features/games/music/music_screen.dart';
import 'package:autism_app/features/games/puzzle/puzzle_game.dart';
import 'package:autism_app/features/games/puzzle/puzzle_game_screen.dart';
import 'package:autism_app/features/games/seek/seek_find_screen.dart';
import 'package:autism_app/data/seed/scenes.dart';
import 'package:autism_app/features/parent/add_pictogram_screen.dart';
import 'package:autism_app/features/parent/category_widgets.dart';
import 'package:autism_app/features/schedule/schedule_screen.dart';
import 'package:autism_app/features/settings/settings_provider.dart';
import 'package:autism_app/features/stories/stories_list_screen.dart';
import 'package:autism_app/features/stories/story_reader_screen.dart';

/// « Parler » et les tableaux avec de fausses données : phrase guidée au
/// toucher, et rendu sans débordement sur téléphone et tablette, en
/// français et en arabe.
///
/// Captures d'écran (dans build/screenshots) :
///   set SAWTI_SCREENSHOTS=1 && flutter test test/communication_screen_test.dart
void main() {
  final screenshots = Platform.environment['SAWTI_SCREENSHOTS'] == '1';
  late SharedPreferences prefs;

  setUpAll(() async {
    // Son et animations coupés : pas de plugin de voix, et des écrans fixes.
    SharedPreferences.setMockInitialValues({
      'sensory_settings': jsonEncode({
        'sonActive': false,
        'animationsActives': false,
      }),
    });
    prefs = await SharedPreferences.getInstance();
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('flutter_tts'),
          (call) async => 1,
        );
    // Le menu des jeux garde des images hors ligne.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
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

  // Pas de réseau en test : les images en ligne deviennent des assets.
  final assets = [for (final p in pictograms) p.image];
  final words = [
    for (final (i, p) in withSentenceWords(pictograms).indexed)
      p.image.startsWith('assets/')
          ? p
          : Pictogram(
              id: p.id,
              labelFr: p.labelFr,
              labelAr: p.labelAr,
              image: assets[i % assets.length],
              category: p.category,
              role: p.role,
            ),
  ];
  Pictogram word(String id) => words.firstWhere((p) => p.id == id);
  final favorite = Sentence.of(
    [word('mot_je'), word('mot_veux'), word('manger')],
    useCount: 2,
    favorite: true,
  );

  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    required Size size,
    String locale = 'fr',
    bool connected = true,
    bool settle = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        childrenProvider.overrideWith(
          (ref) =>
              Stream.value([if (connected) lina.copyWith(language: locale)]),
        ),
        selectedChildIdProvider.overrideWith(_LinaSelected.new),
        pictogramsProvider.overrideWith((ref) => Stream.value(pictograms)),
        if (connected) allPictogramsProvider.overrideWithValue(words),
        sentencesProvider.overrideWith((ref) => Stream.value([favorite])),
        sentenceRepositoryProvider.overrideWithValue(null),
        choiceBoardRepositoryProvider.overrideWithValue(null),
        routineRepositoryProvider.overrideWithValue(null),
        progressRepositoryProvider.overrideWithValue(null),
        eventsProvider.overrideWith(
          (ref) => Stream.value([
            AgendaEvent(
              id: 'e1',
              day: DateUtils.dateOnly(DateTime.now()),
              titleFr: 'Médecin',
              titleAr: 'الطبيب',
              time: '14:30',
              pictogram: assets.first,
              storyId: 'medecin',
            ),
            AgendaEvent(
              id: 'e2',
              day: mondayOf(DateTime.now()),
              titleFr: 'Anniversaire de Lina',
              titleAr: 'عيد ميلاد لينا',
            ),
          ]),
        ),
        categoryRepositoryProvider.overrideWithValue(null),
        categoriesProvider.overrideWith(
          (ref) => Stream.value([
            PictogramCategory(
              id: 'c1',
              labelFr: 'Mes préférés',
              labelAr: 'المفضلة عندي',
              pictogramIds: const ['manger', 'boire', 'eau', 'jouer'],
              createdAt: DateTime(2026, 11, 29),
            ),
          ]),
        ),
        pictogramRepositoryProvider.overrideWithValue(null),
        storiesProvider.overrideWith(
          (ref) => Stream.value([
            for (final t in storyTemplates)
              Story(
                id: t.id,
                titreFr: t.titreFr,
                titreAr: t.titreAr,
                creeLe: DateTime(2026, 11, 29),
                pages: [
                  for (final (i, page) in t.pages.indexed)
                    page.copyWith(image: assets[i % assets.length]),
                ],
              ),
          ]),
        ),
        routinesProvider.overrideWith(
          (ref) => Stream.value([
            for (final moment in routineMoments.keys)
              Routine(
                id: 'r_$moment',
                name: moment,
                moment: moment,
                steps: const [
                  RoutineStep(pictogramId: 'se_laver', durationMinutes: 5),
                  RoutineStep(pictogramId: 's_habiller', durationMinutes: 5),
                ],
                rewardIds: const [
                  'activite_ballon',
                  'activite_tablette',
                  'eau',
                ],
              ),
          ]),
        ),
        choiceBoardsProvider.overrideWith(
          (ref) => Stream.value([
            ChoiceBoard(
              id: 'd',
              firstId: 'activite_devoirs',
              optionIds: const ['activite_tablette', 'activite_ballon'],
              createdAt: DateTime(2026, 11, 29),
            ),
            ChoiceBoard(
              id: 'b',
              optionIds: const ['activite_ballon', 'manger', 'eau'],
              createdAt: DateTime(2026, 11, 28),
            ),
          ]),
        ),
      ],
    );
    addTearDown(container.dispose);
    // Nouvelle clé : l'état de l'écran précédent n'est pas gardé.
    _shotKey = GlobalKey();
    // Un fichier encore en chargement dans un test fini ne finirait jamais.
    rootBundle.clear();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: UniqueKey(),
        container: container,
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
                home: screen,
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 200; i++) {
      if (find.byWidget(screen).evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      // Images en ligne : leur attente tourne sans fin en test.
      await tester.pump(const Duration(milliseconds: 300));
    }
    final context = tester.element(find.byWidget(screen));
    await tester.runAsync(() async {
      for (final image in {...assets, 'assets/avatars/chat.webp'}) {
        if (!context.mounted) return;
        await precacheImage(AssetImage(image), context, onError: (_, _) {});
      }
    });
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    if (!screenshots) return;
    await tester.runAsync(() async {
      final boundary =
          tester.renderObject(find.byKey(_shotKey)) as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/screenshots/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder tile(String id) => find.byKey(ValueKey(id));
  List<String> sentence() => [
    for (final p in container.read(sentenceProvider)) p.id,
  ];

  // Un seul test par langue : les traductions restent en cache entre tests.
  testWidgets('Français : phrase guidée, puis tableaux et tablette', (
    tester,
  ) async {
    await pump(tester, const CommunicationScreen(), size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    // Étape « Qui ? » : des personnes, pas d'actions.
    expect(tile('mot_je'), findsOneWidget);
    expect(tile('mot_mange'), findsNothing);
    await shot(tester, 'parler_phone_qui');

    await tap(tester, tile('mot_je'));
    // Un seul « qui » : on passe à l'action.
    expect(tile('mot_tu'), findsNothing);
    await shot(tester, 'parler_phone_action');
    await tap(tester, tile('mot_joue'));
    await tap(tester, find.text('Petits mots'));
    await tap(tester, tile('lien_dans'));
    // « dans » : des lieux.
    expect(tile('maison'), findsOneWidget);
    expect(tile('ecole'), findsOneWidget);
    expect(tile('aliment_pomme'), findsNothing);
    await shot(tester, 'parler_phone_lieux');
    await tap(tester, tile('maison'));
    expect(sentence(), ['mot_je', 'mot_joue', 'lien_dans', 'maison']);
    expect(find.text('Je joue dans la maison.'), findsOneWidget);
    await shot(tester, 'parler_phone_liaison');

    // Changer la personne sans tout refaire.
    await tap(tester, find.text('Qui ?').last);
    await tap(tester, find.text('Personnes'));
    await tap(tester, tile('maman'));
    expect(find.text('Maman joue dans la maison.'), findsOneWidget);

    // Lire : chaque mot à son tour, sans erreur.
    await tap(tester, find.text('Lire'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tap(tester, find.byIcon(Icons.delete_sweep_outlined));
    expect(sentence(), isEmpty);

    // Favoris : un appui remplit le train.
    await tap(tester, find.text('Favoris'));
    await shot(tester, 'parler_phone_favoris');
    await tap(tester, find.text('Je veux manger.'));
    expect(sentence(), ['mot_je', 'mot_veux', 'manger']);
    await tester.pump(const Duration(seconds: 4));

    // Toutes les images : dit le mot, sans toucher à la phrase.
    await tap(tester, find.text('Toutes les images'));
    await tap(tester, tile('eau'));
    expect(sentence(), ['mot_je', 'mot_veux', 'manger']);
    await shot(tester, 'parler_phone_toutes');
    expect(tester.takeException(), isNull);

    // Tablette, petit téléphone et téléphone en paysage.
    for (final (name, size) in const [
      ('tablette', Size(1280, 800)),
      ('petit', Size(320, 568)),
      ('paysage', Size(740, 360)),
    ]) {
      await pump(tester, const CommunicationScreen(), size: size);
      await shot(tester, 'parler_vide_$name');
      await tap(tester, tile('mot_je'));
      await tap(tester, tile('mot_veux'));
      await tap(tester, tile('manger'));
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'parler_$name');
    }

    for (final (name, size) in const [
      ('phone', Size(390, 844)),
      ('tablette', Size(1280, 800)),
      ('paysage', Size(740, 360)),
    ]) {
      await pump(tester, const BoardsScreen(), size: size);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'tableaux_$name');
      await pump(tester, const FirstThenScreen(), size: size);
      expect(tester.takeException(), isNull, reason: name);
      // La tâche vient du parent : la toucher ne change rien.
      await tester.tap(find.text('devoirs'));
      await tester.pumpAndSettle();
      await shot(tester, 'dabord_$name');
      await tester.tap(find.text('Fini'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'dabord_recompense_$name');
      await tester.tap(find.byKey(const ValueKey('choix_activite_tablette')));
      await tester.pumpAndSettle();
      expect(find.text('Maintenant : tablette'), findsWidgets);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'dabord_fini_$name');

      // « D'abord » la routine, « Ensuite » la récompense choisie.
      for (final key in prefs.getKeys().toList()) {
        if (key.startsWith('routine_progress_')) await prefs.remove(key);
      }
      await pump(tester, const ScheduleScreen(), size: size);
      expect(
        find.text('Ensuite'),
        size.height >= 500 ? findsOneWidget : findsNothing,
      );
      await shot(tester, 'routine_$name');
      await tester.tap(find.byIcon(Icons.check_rounded).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.check_rounded).last);
      await tester.pumpAndSettle();
      expect(find.text('Bravo ! Choisis ta récompense.'), findsWidgets);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'routine_recompense_$name');
      await tester.tap(find.byKey(const ValueKey('choix_activite_ballon')));
      await tester.pumpAndSettle();
      expect(find.text('Maintenant : ballon'), findsWidgets);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'routine_choisie_$name');
      // App fermée puis rouverte : le choix est gardé.
      await pump(tester, const ScheduleScreen(), size: size);
      expect(find.text('Maintenant : ballon'), findsWidgets);

      await pump(tester, const ChoiceScreen(), size: size);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'choisis_$name');
    }
    // Histoires : même style, sans débordement.
    for (final (name, size) in const [
      ('phone', Size(390, 844)),
      ('petit', Size(320, 568)),
      ('tablette', Size(1280, 800)),
      ('paysage', Size(740, 360)),
    ]) {
      await pump(tester, const StoriesListScreen(), size: size);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'histoires_$name');
      await pump(
        tester,
        const StoryReaderScreen(storyId: 'medecin'),
        size: size,
      );
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'histoire_$name');
      for (var i = 0; i < 7; i++) {
        await tester.tap(
          find.byIcon(
            i == 6 ? Icons.check_rounded : Icons.arrow_forward_rounded,
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      }
      expect(find.text('Bravo !'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: name);
      await shot(tester, 'histoire_fin_$name');
    }

    // Parent pas connecté : rien à voir, comme les autres espaces.
    await pump(
      tester,
      const CommunicationScreen(),
      size: const Size(390, 844),
      connected: false,
    );
    expect(
      find.text('Pas encore de pictogramme, demande à papa ou maman.'),
      findsOneWidget,
    );
    expect(tile('mot_je'), findsNothing);
    expect(find.text('Lire'), findsNothing);
    await shot(tester, 'parler_sans_parent');
    await pump(
      tester,
      const BoardsScreen(),
      size: const Size(390, 844),
      connected: false,
    );
    expect(
      find.text('Pas encore de tableaux, demande à papa ou maman.'),
      findsOneWidget,
    );
    expect(find.text('Je choisis'), findsNothing);

    // « Ma semaine » : un wagon par jour.
    for (final (name, size) in const [
      ('phone', Size(390, 844)),
      ('petit', Size(320, 568)),
      ('tablette', Size(1280, 800)),
      ('paysage', Size(740, 360)),
    ]) {
      await pump(tester, const MyWeekScreen(), size: size);
      expect(tester.takeException(), isNull, reason: name);
      expect(find.text('Médecin'), findsWidgets, reason: name);
      await shot(tester, 'semaine_$name');
    }

    // Choisir une étape : catégories de l'app et du parent, recherche.
    for (final (name, size) in const [
      ('phone', Size(390, 844)),
      ('tablette', Size(1280, 800)),
    ]) {
      await pump(
        tester,
        const Scaffold(
          body: PictogramPicker(
            newCategory: 'routine',
            title: 'Choisir une étape',
            first: ['routine', sentenceCategoryActions],
          ),
        ),
        size: size,
      );
      expect(find.text('Nouvelle image (photo ou ARASAAC)'), findsOneWidget);
      expect(tile('pick_reveil'), findsOneWidget);
      await shot(tester, 'etape_$name');
      await tap(tester, find.text('Mes préférés'));
      expect(tile('pick_eau'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'pomme');
      await tester.pumpAndSettle();
      expect(tile('pick_aliment_pomme'), findsOneWidget);
      expect(tile('pick_reveil'), findsNothing);
      expect(tester.takeException(), isNull, reason: name);
    }

    // Nouvelle catégorie : « Enregistrer » à partir de 4 images.
    await pump(
      tester,
      const CategoryEditorScreen(),
      size: const Size(500, 2400),
    );
    FilledButton save() => tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Enregistrer'),
    );
    for (final id in ['manger', 'boire', 'eau']) {
      await tap(tester, tile('cat_$id'));
    }
    expect(save().onPressed, isNull);
    expect(find.text('3 image(s) choisie(s) · 4 au minimum'), findsOneWidget);
    await tap(tester, tile('cat_dormir'));
    expect(save().onPressed, isNotNull);
    expect(tester.takeException(), isNull);
    await pump(
      tester,
      const CategoryEditorScreen(),
      size: const Size(390, 844),
    );
    await shot(tester, 'categorie_phone');

    // Ajouter un pictogramme : catégorie et voix.
    await pump(
      tester,
      const AddPictogramScreen(category: sentenceCategoryActions),
      size: const Size(390, 1100),
    );
    expect(find.text('Actions'), findsOneWidget);
    expect(find.text('Ma voix'), findsOneWidget);
    await shot(tester, 'ajout_phone');
    await tap(tester, find.text('Actions'));
    expect(find.text('Activités'), findsWidgets);
    expect(find.text('Aliments'), findsWidgets);
    expect(find.text('Mes préférés'), findsWidgets);
    expect(find.text('Nouvelle catégorie'), findsWidgets);
    await shot(tester, 'ajout_categories');
    expect(tester.takeException(), isNull);

    await pump(tester, const ChoiceScreen(), size: const Size(390, 844));
    await tester.tap(find.text('ballon'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Choisir encore'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot(tester, 'choisis_grand');
  });

  testWidgets('Arabe : de droite à gauche, sans débordement', (tester) async {
    await pump(
      tester,
      const CommunicationScreen(),
      size: const Size(390, 844),
      locale: 'ar',
    );
    expect(
      Directionality.of(tester.element(tile('mot_je'))),
      TextDirection.rtl,
    );
    await tap(tester, tile('mot_nous'));
    await tap(tester, tile('mot_mange'));
    await tap(tester, tile('aliment_pomme'));
    await tap(tester, tile('lien_et'));
    await tap(tester, tile('aliment_banane'));
    expect(find.text('نحن نأكل تفاحة وموزة.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shot(tester, 'parler_arabe');

    await pump(
      tester,
      const CommunicationScreen(),
      size: const Size(1280, 800),
      locale: 'ar',
    );
    await tap(tester, tile('mot_je'));
    await tap(tester, tile('mot_veux'));
    expect(tester.takeException(), isNull);
    await shot(tester, 'parler_arabe_tablette');
    await pump(
      tester,
      const FirstThenScreen(),
      size: const Size(1280, 800),
      locale: 'ar',
    );
    expect(tester.takeException(), isNull);
    await shot(tester, 'dabord_arabe');

    // « Ma semaine » : un wagon par jour.
    for (final (name, size) in const [
      ('phone', Size(390, 844)),
      ('petit', Size(320, 568)),
      ('tablette', Size(1280, 800)),
      ('paysage', Size(740, 360)),
    ]) {
      await pump(tester, const MyWeekScreen(), size: size, locale: 'ar');
      expect(tester.takeException(), isNull, reason: name);
      expect(find.text('الطبيب'), findsWidgets, reason: name);
      await shot(tester, 'semaine_arabe_$name');
    }

    // « Ma journée » : compteur dans le bon sens, bouton loin du nuage.
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith('routine_progress_')) await prefs.remove(key);
    }
    for (final (name, size) in const [
      ('tablette', Size(1280, 800)),
      ('petit', Size(320, 568)),
    ]) {
      await pump(tester, const ScheduleScreen(), size: size, locale: 'ar');
      expect(tester.takeException(), isNull, reason: name);
      expect(
        tester.widget<Text>(find.text('0 / 2')).textDirection,
        TextDirection.ltr,
      );
      // En arabe, le nuage est en bas à gauche (16 + 64 px).
      expect(
        tester.getRect(find.byIcon(Icons.check_rounded)).left,
        greaterThan(90),
      );
      // Le mot du bouton se lit même sur un petit écran.
      expect(tester.getSize(find.text('انتهيت!')).width, greaterThan(30));
      await shot(tester, 'routine_arabe_$name');
    }
  });

  for (final locale in const ['ar', 'fr']) {
    testWidgets('Jeux ($locale) : style « Compter », sans débordement', (
      tester,
    ) async {
      // Les jeux : menu, choix de la catégorie, parties, fin et pause.
      for (final (name, size) in const [
        ('phone', Size(390, 844)),
        ('petit', Size(320, 568)),
        ('tablette', Size(1280, 800)),
        ('paysage', Size(740, 360)),
      ]) {
        final id = '${locale}_$name';
        await pump(tester, const GamesMenuScreen(), size: size, locale: locale);
        expect(tester.takeException(), isNull, reason: id);
        // Niveaux 2 et 3 de chaque jeu : pas encore débloqués.
        expect(
          find.byIcon(Icons.lock_rounded),
          // Le jeu des sons est caché : le son est coupé dans ces tests
          // (le coin musique a son propre espace).
          findsNWidgets(2 * (GameType.menuGames.length - 1)),
        );
        await shot(tester, 'jeux_$id');

        await pump(
          tester,
          const GamePlayScreen(game: GameType.imageWord, level: 1),
          size: size,
          locale: locale,
          // Les catégories de « Parler » ont des images en ligne.
          settle: false,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        expect(find.byType(TrainPage), findsOneWidget, reason: id);
        expect(tester.takeException(), isNull, reason: id);
        await shot(tester, 'jeux_categories_$id');

        final strings = GameStrings(
          locale,
          jsonDecode(
            File('assets/translations/$locale/games.json').readAsStringSync(),
          ) as Map<String, dynamic>,
        );
        for (final (game, screen) in [
          for (final level in [1, 3])
            (
              'emotions_$level',
              GameScreen(
                game: GameType.emotions,
                level: level,
                strings: strings,
                questions: buildEmotionQuestions(
                  level: level,
                  strings: strings,
                  random: Random(1),
                ),
                onReplay: () {},
                onBack: () {},
              ),
            ),
          (
            'image_mot',
            GameScreen(
              game: GameType.imageWord,
              level: 1,
              strings: strings,
              questions: buildImageWordQuestions(
                pool: words,
                category: imageWordCategories.first,
                level: 1,
                strings: strings,
                random: Random(1),
              ),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          (
            'memoire',
            MemoryGameScreen(
              level: 1,
              strings: strings,
              cards: buildMemoryCards(level: 1, pool: words, random: Random(1)),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          (
            'tri',
            SortingGameScreen(
              level: 1,
              strings: strings,
              round: buildSortingRound(level: 1, random: Random(1)),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          (
            'sequence_choix',
            SequencePicker(
              routines: [RoutineSequence.from(morningRoutine, pictograms)!],
              onPick: (_) {},
              onBack: () {},
            ),
          ),
          (
            'sequence',
            SequenceGameScreen(
              level: 3,
              strings: strings,
              rounds: buildSequenceRounds(
                level: 3,
                random: Random(1),
                routine: RoutineSequence.from(morningRoutine, pictograms),
              ),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          ('lettres_accueil', const HomeScreen()),
          ('lettres', const LettersSpaceScreen()),
          ('lettres_ecrire', const TraceScreen()),
          (
            'range_mots',
            SequenceGameScreen(
              game: GameType.words,
              level: 3,
              strings: strings,
              rounds: buildWordRounds(
                level: 3,
                language: locale,
                available: words,
                random: Random(2),
              ),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          (
            'sons',
            GameScreen(
              game: GameType.sounds,
              level: 3,
              strings: strings,
              questions: buildSoundQuestions(
                level: 3,
                sounds: [
                  for (final seed in soundSeeds)
                    (seed: seed, file: 'assets/sounds/success.wav'),
                ],
                strings: strings,
                random: Random(1),
              ),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          (
            'clavier',
            Scaffold(
              body: SafeArea(
                child: Directionality(
                  textDirection: locale == 'ar'
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: SingleChildScrollView(
                    child: WriteTab(language: locale),
                  ),
                ),
              ),
            ),
          ),
          ('lettres_decouvrir', const LettersDiscoverScreen()),
          (
            'lettres_trouve',
            GameScreen(
              game: GameType.findLetter,
              level: 3,
              strings: strings,
              questions: buildFindLetterQuestions(
                level: 3,
                profile: const LettersProfile(),
                strings: strings,
                random: Random(1),
              ),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          (
            'lettres_premiere',
            GameScreen(
              game: GameType.firstLetter,
              level: 3,
              strings: strings,
              questions: buildFirstLetterQuestions(
                level: 3,
                profile: const LettersProfile(),
                pictograms: pictograms,
                strings: strings,
                random: Random(4),
              ),
              onReplay: () {},
              onBack: () {},
            ),
          ),
          (
            'puzzle_choix',
            PuzzlePicker(
              images: puzzleImages(child: lina, pictograms: pictograms),
              language: locale,
              onPick: (_) {},
              onBack: () {},
            ),
          ),
          for (final level in [1, 3])
            (
              'puzzle_$level',
              PuzzleGameScreen(
                level: level,
                image: puzzleImages(child: null, pictograms: pictograms).first,
                strings: strings,
                random: Random(1),
                onReplay: () {},
                onBack: () {},
              ),
            ),
          (
            'miroir',
            MirrorGameScreen(
              level: 1,
              challenges: buildMirrorChallenges(level: 3, random: Random(2)),
              strings: strings,
              onReplay: () {},
              onBack: () {},
            ),
          ),
          // Les visages à imiter du miroir, tous ensemble.
          (
            'miroir_visages',
            Scaffold(
              body: GridView.count(
                crossAxisCount: 5,
                padding: const EdgeInsets.all(8),
                children: [
                  for (final c in MirrorChallenge.values)
                    MirrorFace(look: c.look),
                ],
              ),
            ),
          ),
          for (final (mode, instrument) in const [
            (MusicMode.free, Instrument.xylophone),
            (MusicMode.free, Instrument.piano),
            (MusicMode.free, Instrument.flute),
            (MusicMode.free, Instrument.percussion),
            (MusicMode.repeat, Instrument.percussion),
            (MusicMode.rhymes, Instrument.piano),
          ])
            (
              'musique_${mode.name}_${instrument.name}',
              MusicScreen(
                level: 2,
                strings: strings,
                onBack: () {},
                initialMode: mode,
                initialInstrument: instrument,
              ),
            ),
          (
            'cherche_choix',
            ScenePicker(
              level: 2,
              unlocked: 2,
              onLevel: (_) {},
              onPick: (_) {},
              onBack: () {},
            ),
          ),
          // Les 5 scènes : niveau 1 (facile) pour la cuisine, 2 (moyen)
          // pour la chambre, 3 (difficile) pour les autres.
          for (final (scene, level) in [
            for (final scene in searchScenes)
              (
                scene,
                switch (scene.kind) {
                  SceneKind.cuisine => 1,
                  SceneKind.chambre => 2,
                  _ => 3,
                },
              ),
          ])
            (
              'cherche_${scene.id}',
              SeekFindScreen(
                level: level,
                scene: scene,
                targets: buildSeekTargets(
                  scene: scene,
                  level: level,
                  random: Random(1),
                ),
                strings: strings,
                onReplay: () {},
                onBack: () {},
              ),
            ),
          (
            'fin',
            Builder(
              builder: (context) => Scaffold(
                backgroundColor: trainBackground(context),
                body: GameEndView(
                  result: const GameResult(
                    stars: 2,
                    score: 8,
                    total: 10,
                    levelUnlocked: true,
                  ),
                  onReplay: () {},
                  onBack: () {},
                ),
              ),
            ),
          ),
        ]) {
          await pump(
            tester,
            screen,
            size: size,
            locale: locale,
            settle:
                !game.startsWith('lettres') &&
                !game.startsWith('emotions') &&
                game != 'range_mots' &&
                game != 'sons' &&
                // Minuteries et animations qui tournent (miroir, musique,
                // mascotte), images en ligne (cherche et trouve).
                !game.startsWith('puzzle_') &&
                !game.startsWith('miroir') &&
                !game.startsWith('musique') &&
                !game.startsWith('cherche'),
          );
          if (game == 'lettres_decouvrir' || game == 'lettres_ecrire') {
            // Les textes de l'enfant se chargent.
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 100)),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            if (game == 'lettres_decouvrir') {
              expect(find.byType(LetterGlyph), findsWidgets, reason: id);
            }
          }
          expect(tester.takeException(), isNull, reason: '$game $id');
          await shot(tester, 'jeux_${game}_$id');
        }
      }
      await pump(
        tester,
        const GamesMenuScreen(),
        size: const Size(390, 844),
        connected: false,
        locale: locale,
      );
      expect(find.byIcon(Icons.lock_rounded), findsNothing);
      // Fin des attentes du cache d'images (pas de réseau en test).
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await tester.pump(const Duration(seconds: 11));
    });
  }
}

GlobalKey _shotKey = GlobalKey();

class _LinaSelected extends SelectedChildId {
  @override
  String? build() => 'lina';
}

/// Les vraies polices de l'espace enfant, pour des tailles exactes.
Future<void> _loadFonts() async {
  final fonts = Directory('assets/fonts')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.contains('Baloo') && f.path.endsWith('.ttf'));
  final loader = FontLoader(AppTheme.childFont);
  for (final file in fonts) {
    final bytes = await file.readAsBytes();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  try {
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  } catch (_) {
    // Icônes en carrés : sans effet sur les vérifications.
  }
}
