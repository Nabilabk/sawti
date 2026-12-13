import 'package:flutter/widgets.dart' show ValueKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/scanning.dart';
import '../core/widgets/deferred_screen.dart';
import '../features/parent/home_layout_screen.dart';
import '../core/widgets/offline_banner.dart';
import '../data/models/routine.dart';
import '../data/models/story.dart';
import '../features/communication/communication_screen.dart';
import '../features/games/game_play_screen.dart';
import '../features/games/game_rules.dart';
import '../features/games/game_type.dart';
import '../features/games/games_menu_screen.dart';
import '../features/home/home_screen.dart';
import '../data/models/pictogram_category.dart';
import '../features/parent/add_pictogram_screen.dart';
import '../features/parent/category_widgets.dart';
import '../features/settings/settings_screen.dart';
import '../features/parent/child_pictograms_screen.dart';
import '../features/parent/parent_screen.dart';
import '../features/parent/routine_editor_screen.dart';
import '../features/parent/routines_screen.dart';
import '../features/parent/signup_screen.dart';
import '../features/parent/therapists_screen.dart';
import '../features/progress/progress_screen.dart' deferred as progress;
import '../features/schedule/schedule_screen.dart';
import '../features/rewards/stars_screen.dart';
import '../features/stories/parent/stories_manage_screen.dart'
    deferred as stories_manage;
import '../features/stories/parent/story_editor_screen.dart'
    deferred as story_editor;
import '../features/stories/stories_list_screen.dart' deferred as stories;
import '../features/boards/boards_screen.dart';
import '../features/boards/choice_screen.dart';
import '../features/boards/first_then_screen.dart';
import '../features/boards/parent_choice_boards_screen.dart';
import '../features/communication/parent_sentences_screen.dart';
import '../features/stories/story_reader_screen.dart' deferred as story_reader;
import '../features/about/about_screen.dart';
import '../features/about/privacy_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_provider.dart';
import '../features/calm/breathing_screen.dart';
import '../features/cards/print_cards_screen.dart';
import '../features/calm/calm_home_screen.dart';
import '../features/calm/counting_screen.dart';
import '../features/calm/sounds_screen.dart';
import '../features/agenda/agenda_parent_screen.dart';
import '../features/album/album_screen.dart';
import '../features/agenda/my_week_screen.dart';
import '../features/counting/counting_parent_screen.dart';
import '../features/parent/co_parents_screen.dart';
import '../features/counting/counting_space_screen.dart';
import '../features/counting/discover_screen.dart';
import '../features/calm/thermometer_screen.dart';
import '../features/calm/wait_screen.dart';
import '../features/letters/letters_discover_screen.dart';
import '../features/letters/letters_space_screen.dart';
import '../features/letters/trace_screen.dart';
import '../features/mood/mood_checkin_screen.dart';
import '../features/library/library_screen.dart';
import '../features/search/parent_search_screen.dart';
import '../features/drawing/coloring_pages.dart';
import '../features/drawing/coloring_screen.dart';
import '../features/drawing/draw_screen.dart';
import '../features/drawing/drawing_gallery.dart';
import '../features/drawing/drawing_home_screen.dart';
import '../features/drawing/guided_drawings.dart';
import '../features/drawing/guided_screen.dart';
import '../features/profile/who_are_you_screen.dart';
import '../features/home/access_control.dart';
import '../features/home/time_up_screen.dart';
import '../features/help/help_screen.dart';
import '../features/setup/smart_setup_screen.dart';
import '../features/emergency/emergency_card_screen.dart';
import '../features/emergency/my_card_screen.dart';
import '../features/rest/bedtime.dart';
import '../features/rest/good_night_screen.dart';

/// Chemins de navigation de l'application.
class AppRoutes {
  AppRoutes._();

  /// Accueil enfant.
  static const String home = '/';

  /// Tableau de pictogrammes.
  static const String communication = '/communication';

  /// Espace parent.
  static const String parent = '/parent';

  /// Espace de planification.
  static const String schedule = '/schedule';

  /// Choix du jeu.
  static const String games = '/games';

  /// Une partie de [game] au [level] donnÃ©.
  static String playGame(GameType game, int level) =>
      '/games/${game.id}?level=$level';

  /// Espace « Musique » (le coin musique, à part des jeux).
  static const String music = '/music';

  /// Espace Â« J'apprends Ã  compter Â».
  static const String counting = '/counting';

  /// Â« DÃ©couvrir Â» les nombres de 1 Ã  20.
  static const String countingDiscover = '/counting/discover';

  /// Une partie d'un jeu de compter ([GameType.isCounting]).
  static String playCounting(GameType game, int level) =>
      '/counting/${game.id}?level=$level';

  /// Espace Â« Lettres Â».
  static const String letters = '/letters';

  /// Â« DÃ©couvrir Â» les lettres de l'alphabet.
  static const String lettersDiscover = '/letters/discover';

  /// Â« J'Ã©cris Â» : tracer les lettres et les chiffres au doigt.
  static const String lettersTrace = '/letters/trace';

  /// Une partie d'un jeu de lettres ([GameType.isLetters]).
  static String playLetters(GameType game, int level) =>
      '/letters/${game.id}?level=$level';

  /// Â« Ma semaine Â» : l'agenda de la semaine cÃ´tÃ© enfant.
  static const String myWeek = '/schedule/week';

  /// L'agenda de l'enfant actif (cÃ´tÃ© parent).
  static const String agenda = '/parent/agenda';

  /// Les parents de l'enfant actif (co-parent : invitation, retrait).
  static const String coParents = '/parent/parents';

  /// RÃ©glages et progrÃ¨s de l'espace Â« Compter Â» (cÃ´tÃ© parent).
  static const String countingSettings = '/parent/counting';

  /// Histoires sociales de l'enfant actif.
  static const String stories = '/stories';

  /// Tableaux de l'enfant : Â« D'abord / Ensuite Â» et Â« Je choisis Â».
  static const String boards = '/boards';
  static const String choice = '/boards/choice';

  static const String firstThen = '/boards/first-then';

  /// Phrases prÃªtes et tableaux Â« Je choisis Â», cÃ´tÃ© parent.
  static const String parentSentences = '/parent/sentences';
  static const String parentChoices = '/parent/choices';

  /// Lecture de l'histoire [storyId].
  static String readStory(String storyId) => '/stories/$storyId';

  /// Mes Ã©toiles (autocollants).
  static const String stars = '/stars';

  /// Coin calme et ses outils.
  static const String calm = '/calm';
  static const String calmBreathing = '/calm/breathing';
  static const String calmCounting = '/calm/counting';
  static const String calmSounds = '/calm/sounds';
  static const String calmThermometer = '/calm/thermometer';

  /// Minuteur « J'attends » du coin calme.
  static const String calmWait = '/calm/wait';

  /// Â« Comment je me sens ? Â»
  static const String mood = '/mood';

  /// Ã€ propos et confidentialitÃ©.
  static const String about = '/about';
  static const String privacy = '/about/privacy';

  /// Accueil guidÃ© de la premiÃ¨re ouverture.
  static const String onboarding = '/onboarding';

  /// Inscription d'un parent.
  static const String signup = '/parent/signup';

  /// Pictogrammes de l'enfant actif.
  static const String pictograms = '/parent/pictograms';

  /// Ajout d'un pictogramme avec une photo.
  static const String editCategory = '/parent/pictograms/category';

  /// Nouveau pictogramme. Avec une catÃ©gorie dans `extra`, le pictogramme
  /// crÃ©Ã© est renvoyÃ© Ã  l'Ã©cran qui l'attend.
  static const String addPictogram = '/parent/pictograms/add';

  /// Routines de l'enfant actif.
  static const String routines = '/parent/routines';

  /// CrÃ©ation d'une routine, ou modification si une [Routine] est passÃ©e
  /// dans `extra`.
  static const String editRoutine = '/parent/routines/edit';

  /// Histoires de l'enfant actif, cÃ´tÃ© parent.
  static const String parentStories = '/parent/stories';

  /// CrÃ©ation d'une histoire, ou modification si une [Story] est passÃ©e
  /// dans `extra`.
  static const String editStory = '/parent/stories/edit';

  /// RÃ©glages sensoriels.
  static const String settings = '/parent/settings';

  /// ProgrÃ¨s de l'enfant actif (graphiques et indicateurs).
  static const String progress = '/parent/progress';

  /// ThÃ©rapeutes de l'enfant actif (invitation par code, retrait).
  static const String therapists = '/parent/therapists';

  /// BibliothÃ¨que des modÃ¨les partagÃ©s par les familles.
  static const String library = '/parent/library';

  /// Recherche dans les donnÃ©es de l'enfant actif (hors ligne).
  static const String parentSearch = '/parent/search';

  /// Â« Je dessine Â» : dessin libre, coloriage et Â« Mes dessins Â».
  static const String drawing = '/drawing';
  static const String drawingFree = '/drawing/free';
  static const String coloring = '/drawing/coloring';
  static String coloringPage(String pageId) => '/drawing/coloring/$pageId';
  static const String drawingGallery = '/drawing/gallery';

  /// Reprendre le dessin pas fini, ou dessiner l'idÃ©e du jour.
  static const String drawingResume = '/drawing/free?suite=1';
  static String drawingIdea(String ideaId) =>
      '/drawing/free?idee=${Uri.encodeQueryComponent(ideaId)}';

  /// Â« Dessine avec moi Â» : le choix, puis un dessin pas Ã  pas.
  static const String guided = '/drawing/guided';
  static String guidedDrawing(String id) => '/drawing/guided/$id';

  /// Galerie des dessins de l'enfant actif, cÃ´tÃ© parent.
  static const String parentDrawings = '/parent/drawings';

  /// « Mon album » : sous « Mes étoiles », pour suivre le même réglage du
  /// contrôle parental ; et le même album côté parent.
  static const String album = '/stars/album';
  static const String parentAlbum = '/parent/album';

  /// Cartes, routines et tableaux à imprimer.
  static const String printCards = '/parent/cards';

  /// Ã‰cran parent Â« Accueil de l'enfant Â».
  static const String homeLayout = '/parent/home-layout';

  /// Â« Qui es-tu ? Â» (appareil partagÃ©).
  static const String whoAreYou = '/who';

  /// Â« C'est fini pour aujourd'hui Â» (contrÃ´le parental).
  static const String timeUp = '/fini';

  /// Écran « Aide » de l'espace parent (FAQ et visite guidée).
  static const String help = '/parent/help';

  /// Fiche d'urgence de l'enfant actif (côté parent).
  static const String emergencyCard = '/parent/emergency';

  /// « Ma carte » : la fiche d'urgence en grand, côté enfant.
  static const String myCard = '/ma-carte';

  /// Configuration intelligente (questionnaire) de l'enfant [childId].
  /// [thenHome] : à la fin, aller à l'accueil de l'enfant.
  static String smartSetup({String? childId, bool thenHome = false}) => Uri(
    path: '/parent/setup',
    queryParameters: {'enfant': ?childId, if (thenHome) 'fin': 'accueil'},
  ).toString();
}

/// Les Ã©crans sont des sous-routes de l'accueil : le bouton retour
/// ramÃ¨ne toujours l'enfant Ã  l'accueil.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    redirect: (context, state) {
      final done =
          ref.read(sharedPreferencesProvider).getBool(onboardingDoneKey) ??
          false;
      if (!done && state.matchedLocation != AppRoutes.onboarding) {
        return AppRoutes.onboarding;
      }
      // Appareil partagÃ© : Â« Qui es-tu ? Â» Ã  l'ouverture, avant l'accueil.
      if (state.matchedLocation == AppRoutes.home &&
          ref.read(settingsProvider).appareilPartage &&
          !ref.read(childChosenProvider)) {
        return AppRoutes.whoAreYou;
      }
      // ContrÃ´le parental : temps de l'app fini â†’ Ã©cran de fin ; espace
      // fermÃ© (horaire, temps limite, routine) â†’ retour Ã  l'accueil.
      final location = state.matchedLocation;
      if (countsAsChildTime(location) && ref.read(appTimeUpProvider)) {
        return AppRoutes.timeUp;
      }
      // Heure du coucher : les jeux dorment jusqu'au matin.
      if (ref.read(bedtimeProvider) && closedAtBedtime(location)) {
        return goodNightPath;
      }
      // Entrée dans l'espace enfant après l'heure du coucher (l'heure a pu
      // passer pendant que l'app était fermée, ou dans l'espace parent) :
      // « Bonne nuit » s'affiche d'abord, une fois par nuit.
      if (location == AppRoutes.home &&
          ref.read(bedtimeProvider) &&
          !ref.read(bedtimeSeenProvider)) {
        return goodNightPath;
      }
      final card = cardForPath(location);
      if (card != null &&
          ref.read(cardAccessProvider(card)).block != AccessBlock.none) {
        return AppRoutes.home;
      }
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) =>
            const LightThemeScope(child: OnboardingScreen()),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const ScanScope(child: HomeScreen()),
        routes: [
          GoRoute(
            path: 'communication',
            builder: (context, state) =>
                const ScanScope(child: CommunicationScreen()),
          ),
          GoRoute(
            path: 'schedule',
            builder: (context, state) =>
                const ScanScope(child: ScheduleScreen()),
            routes: [
              GoRoute(
                path: 'week',
                builder: (context, state) => const MyWeekScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'games',
            builder: (context, state) => const GamesMenuScreen(),
            routes: [
              GoRoute(
                path: ':game',
                redirect: (context, state) => switch (GameType.fromId(
                  state.pathParameters['game'] ?? '',
                )) {
                  null => AppRoutes.games,
                  // Le coin musique a son propre espace.
                  GameType.music => AppRoutes.music,
                  _ => null,
                },
                builder: (context, state) => GamePlayScreen(
                  game: GameType.fromId(state.pathParameters['game']!)!,
                  level:
                      int.tryParse(state.uri.queryParameters['level'] ?? '') ??
                      1,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'music',
            // Le niveau de « Répète après moi » est ramené au niveau
            // débloqué par GamePlayScreen.
            builder: (context, state) => const GamePlayScreen(
              game: GameType.music,
              level: GameRules.maxLevel,
            ),
          ),
          GoRoute(
            path: 'counting',
            builder: (context, state) => const CountingSpaceScreen(),
            routes: [
              GoRoute(
                path: 'discover',
                builder: (context, state) => const DiscoverScreen(),
              ),
              GoRoute(
                path: ':game',
                redirect: (context, state) =>
                    GameType.fromId(state.pathParameters['game'] ?? '')
                            ?.isCounting ==
                        true
                    ? null
                    : AppRoutes.counting,
                builder: (context, state) => GamePlayScreen(
                  game: GameType.fromId(state.pathParameters['game']!)!,
                  level:
                      int.tryParse(state.uri.queryParameters['level'] ?? '') ??
                      1,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'letters',
            builder: (context, state) => const LettersSpaceScreen(),
            routes: [
              GoRoute(
                path: 'discover',
                builder: (context, state) => const LettersDiscoverScreen(),
              ),
              GoRoute(
                path: 'trace',
                builder: (context, state) => const TraceScreen(),
              ),
              GoRoute(
                path: ':game',
                redirect: (context, state) =>
                    GameType.fromId(state.pathParameters['game'] ?? '')
                            ?.isLetters ==
                        true
                    ? null
                    : AppRoutes.letters,
                builder: (context, state) => GamePlayScreen(
                  game: GameType.fromId(state.pathParameters['game']!)!,
                  level:
                      int.tryParse(state.uri.queryParameters['level'] ?? '') ??
                      1,
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'stories',
            builder: (context, state) => DeferredScreen(
              load: () => stories.loadLibrary(),
              builder: () => stories.StoriesListScreen(),
            ),
            routes: [
              GoRoute(
                path: ':story',
                builder: (context, state) => DeferredScreen(
                  load: () => story_reader.loadLibrary(),
                  builder: () => story_reader.StoryReaderScreen(
                    storyId: state.pathParameters['story']!,
                  ),
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'boards',
            builder: (context, state) => const ScanScope(child: BoardsScreen()),
            routes: [
              GoRoute(
                path: 'first-then',
                builder: (context, state) =>
                    const ScanScope(child: FirstThenScreen()),
              ),
              GoRoute(
                path: 'choice',
                builder: (context, state) =>
                    const ScanScope(child: ChoiceScreen()),
              ),
            ],
          ),
          GoRoute(
            path: 'drawing',
            builder: (context, state) => const DrawingHomeScreen(),
            routes: [
              GoRoute(
                path: 'free',
                builder: (context, state) => DrawScreen(
                  key: ValueKey(state.uri.toString()),
                  resume: state.uri.queryParameters['suite'] == '1',
                  idea: state.uri.queryParameters['idee'],
                ),
              ),
              GoRoute(
                path: 'guided',
                builder: (context, state) => const GuidedPickerScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    redirect: (context, state) =>
                        guidedDrawingById(state.pathParameters['id'] ?? '') ==
                            null
                        ? AppRoutes.guided
                        : null,
                    builder: (context, state) => GuidedScreen(
                      drawing: guidedDrawingById(state.pathParameters['id']!)!,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'gallery',
                builder: (context, state) => const ChildGalleryScreen(),
              ),
              GoRoute(
                path: 'coloring',
                builder: (context, state) => const ColoringPickerScreen(),
                routes: [
                  GoRoute(
                    path: ':page',
                    redirect: (context, state) =>
                        coloringPageById(state.pathParameters['page'] ?? '') ==
                            null
                        ? AppRoutes.coloring
                        : null,
                    builder: (context, state) => ColoringScreen(
                      page: coloringPageById(state.pathParameters['page']!)!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'stars',
            builder: (context, state) => const StarsScreen(),
            routes: [
              GoRoute(
                path: 'album',
                builder: (context, state) => const AlbumScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'calm',
            builder: (context, state) => const CalmHomeScreen(),
            routes: [
              GoRoute(
                path: 'thermometer',
                builder: (context, state) => const ThermometerScreen(),
              ),
              GoRoute(
                path: 'breathing',
                builder: (context, state) => const BreathingScreen(),
              ),
              GoRoute(
                path: 'counting',
                builder: (context, state) => const CountingScreen(),
              ),
              GoRoute(
                path: 'sounds',
                builder: (context, state) => const SoundsScreen(),
              ),
              GoRoute(
                path: 'wait',
                builder: (context, state) => const WaitScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'bonne-nuit',
            builder: (context, state) => const GoodNightScreen(),
          ),
          GoRoute(
            path: 'ma-carte',
            builder: (context, state) => const MyCardScreen(),
          ),
          GoRoute(
            path: 'who',
            builder: (context, state) => const WhoAreYouScreen(),
          ),
          GoRoute(
            path: 'fini',
            builder: (context, state) => const TimeUpScreen(),
          ),
          GoRoute(
            path: 'mood',
            builder: (context, state) => const MoodCheckInScreen(),
          ),
          GoRoute(
            path: 'about',
            builder: (context, state) => const AboutScreen(),
            routes: [
              GoRoute(
                path: 'privacy',
                builder: (context, state) => const PrivacyScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'parent',
            builder: (context, state) =>
                const ParentSpace(child: ParentScreen()),
            routes: [
              GoRoute(
                path: 'signup',
                builder: (context, state) =>
                    const ParentSpace(child: SignupScreen()),
              ),
              GoRoute(
                path: 'pictograms',
                builder: (context, state) =>
                    const ParentSpace(child: ChildPictogramsScreen()),
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (context, state) => ParentSpace(
                      child: AddPictogramScreen(
                        category: state.extra as String?,
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'category',
                    builder: (context, state) => ParentSpace(
                      child: CategoryEditorScreen(
                        category: state.extra as PictogramCategory?,
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'therapists',
                builder: (context, state) =>
                    const ParentSpace(child: TherapistsScreen()),
              ),
              GoRoute(
                path: 'counting',
                builder: (context, state) =>
                    const ParentSpace(child: CountingParentScreen()),
              ),
              GoRoute(
                path: 'parents',
                builder: (context, state) =>
                    const ParentSpace(child: CoParentsScreen()),
              ),
              GoRoute(
                path: 'agenda',
                builder: (context, state) =>
                    const ParentSpace(child: AgendaParentScreen()),
              ),
              GoRoute(
                path: 'home-layout',
                builder: (context, state) =>
                    const ParentSpace(child: HomeLayoutScreen()),
              ),
              GoRoute(
                path: 'progress',
                builder: (context, state) => ParentSpace(
                  child: DeferredScreen(
                    load: () => progress.loadLibrary(),
                    builder: () => progress.ProgressScreen(),
                  ),
                ),
              ),
              GoRoute(
                path: 'routines',
                builder: (context, state) =>
                    const ParentSpace(child: RoutinesScreen()),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => ParentSpace(
                      child: RoutineEditorScreen(
                        routine: state.extra as Routine?,
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'stories',
                builder: (context, state) => ParentSpace(
                  child: DeferredScreen(
                    load: () => stories_manage.loadLibrary(),
                    builder: () => stories_manage.StoriesManageScreen(),
                  ),
                ),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => ParentSpace(
                      child: DeferredScreen(
                        load: () => story_editor.loadLibrary(),
                        builder: () => story_editor.StoryEditorScreen(
                          story: state.extra as Story?,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'sentences',
                builder: (context, state) =>
                    const ParentSpace(child: ParentSentencesScreen()),
              ),
              GoRoute(
                path: 'album',
                builder: (context, state) =>
                    const ParentSpace(child: AlbumScreen(parent: true)),
              ),
              GoRoute(
                path: 'cards',
                builder: (context, state) =>
                    const ParentSpace(child: PrintCardsScreen()),
              ),
              GoRoute(
                path: 'drawings',
                builder: (context, state) =>
                    const ParentSpace(child: ParentGalleryScreen()),
              ),
              GoRoute(
                path: 'search',
                builder: (context, state) =>
                    const ParentSpace(child: ParentSearchScreen()),
              ),
              GoRoute(
                path: 'library',
                builder: (context, state) =>
                    const ParentSpace(child: LibraryScreen()),
              ),
              GoRoute(
                path: 'choices',
                builder: (context, state) =>
                    const ParentSpace(child: ParentChoiceBoardsScreen()),
              ),
              GoRoute(
                path: 'settings',
                builder: (context, state) =>
                    const ParentSpace(child: SettingsScreen()),
              ),
              GoRoute(
                path: 'help',
                builder: (context, state) =>
                    const ParentSpace(child: HelpScreen()),
              ),
              GoRoute(
                path: 'emergency',
                builder: (context, state) =>
                    const ParentSpace(child: EmergencyCardScreen()),
              ),
              GoRoute(
                path: 'setup',
                builder: (context, state) => ParentSpace(
                  child: SmartSetupScreen(
                    childId: state.uri.queryParameters['enfant'],
                    thenHome: state.uri.queryParameters['fin'] == 'accueil',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Le chemin de l'écran affiché, sans risque : vide tant que le routeur
/// n'a encore ouvert aucun écran (tout premier affichage de l'app, où
/// `router.state` lance « Bad state: No element »).
extension SafeRouterPath on GoRouter {
  String get currentPath => routerDelegate.currentConfiguration.uri.path;
}
