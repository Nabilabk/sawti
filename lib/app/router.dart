import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/parent/home_layout_screen.dart';
import '../core/widgets/offline_banner.dart';
import '../data/models/routine.dart';
import '../data/models/story.dart';
import '../features/communication/communication_screen.dart';
import '../features/games/game_play_screen.dart';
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
import '../features/progress/progress_screen.dart';
import '../features/schedule/schedule_screen.dart';
import '../features/rewards/stars_screen.dart';
import '../features/stories/parent/stories_manage_screen.dart';
import '../features/stories/parent/story_editor_screen.dart';
import '../features/stories/stories_list_screen.dart';
import '../features/boards/boards_screen.dart';
import '../features/boards/choice_screen.dart';
import '../features/boards/first_then_screen.dart';
import '../features/boards/parent_choice_boards_screen.dart';
import '../features/communication/parent_sentences_screen.dart';
import '../features/stories/story_reader_screen.dart';
import '../features/about/about_screen.dart';
import '../features/about/privacy_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_provider.dart';
import '../features/calm/breathing_screen.dart';
import '../features/calm/calm_home_screen.dart';
import '../features/calm/counting_screen.dart';
import '../features/calm/sounds_screen.dart';
import '../features/agenda/agenda_parent_screen.dart';
import '../features/agenda/my_week_screen.dart';
import '../features/counting/counting_parent_screen.dart';
import '../features/parent/co_parents_screen.dart';
import '../features/counting/counting_space_screen.dart';
import '../features/counting/discover_screen.dart';
import '../features/calm/thermometer_screen.dart';
import '../features/letters/letters_discover_screen.dart';
import '../features/letters/letters_space_screen.dart';
import '../features/letters/trace_screen.dart';
import '../features/mood/mood_checkin_screen.dart';
import '../features/profile/who_are_you_screen.dart';
import '../features/home/access_control.dart';
import '../features/home/time_up_screen.dart';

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

  /// Une partie de [game] au [level] donné.
  static String playGame(GameType game, int level) =>
      '/games/${game.id}?level=$level';

  /// Espace « J'apprends à compter ».
  static const String counting = '/counting';

  /// « Découvrir » les nombres de 1 à 20.
  static const String countingDiscover = '/counting/discover';

  /// Une partie d'un jeu de compter ([GameType.isCounting]).
  static String playCounting(GameType game, int level) =>
      '/counting/${game.id}?level=$level';

  /// Espace « Lettres ».
  static const String letters = '/letters';

  /// « Découvrir » les lettres de l'alphabet.
  static const String lettersDiscover = '/letters/discover';

  /// « J'écris » : tracer les lettres et les chiffres au doigt.
  static const String lettersTrace = '/letters/trace';

  /// Une partie d'un jeu de lettres ([GameType.isLetters]).
  static String playLetters(GameType game, int level) =>
      '/letters/${game.id}?level=$level';

  /// « Ma semaine » : l'agenda de la semaine côté enfant.
  static const String myWeek = '/schedule/week';

  /// L'agenda de l'enfant actif (côté parent).
  static const String agenda = '/parent/agenda';

  /// Les parents de l'enfant actif (co-parent : invitation, retrait).
  static const String coParents = '/parent/parents';

  /// Réglages et progrès de l'espace « Compter » (côté parent).
  static const String countingSettings = '/parent/counting';

  /// Histoires sociales de l'enfant actif.
  static const String stories = '/stories';

  /// Tableaux de l'enfant : « D'abord / Ensuite » et « Je choisis ».
  static const String boards = '/boards';
  static const String choice = '/boards/choice';

  static const String firstThen = '/boards/first-then';

  /// Phrases prêtes et tableaux « Je choisis », côté parent.
  static const String parentSentences = '/parent/sentences';
  static const String parentChoices = '/parent/choices';

  /// Lecture de l'histoire [storyId].
  static String readStory(String storyId) => '/stories/$storyId';

  /// Mes étoiles (autocollants).
  static const String stars = '/stars';

  /// Coin calme et ses outils.
  static const String calm = '/calm';
  static const String calmBreathing = '/calm/breathing';
  static const String calmCounting = '/calm/counting';
  static const String calmSounds = '/calm/sounds';
  static const String calmThermometer = '/calm/thermometer';

  /// « Comment je me sens ? »
  static const String mood = '/mood';

  /// À propos et confidentialité.
  static const String about = '/about';
  static const String privacy = '/about/privacy';

  /// Accueil guidé de la première ouverture.
  static const String onboarding = '/onboarding';

  /// Inscription d'un parent.
  static const String signup = '/parent/signup';

  /// Pictogrammes de l'enfant actif.
  static const String pictograms = '/parent/pictograms';

  /// Ajout d'un pictogramme avec une photo.
  static const String editCategory = '/parent/pictograms/category';

  /// Nouveau pictogramme. Avec une catégorie dans `extra`, le pictogramme
  /// créé est renvoyé à l'écran qui l'attend.
  static const String addPictogram = '/parent/pictograms/add';

  /// Routines de l'enfant actif.
  static const String routines = '/parent/routines';

  /// Création d'une routine, ou modification si une [Routine] est passée
  /// dans `extra`.
  static const String editRoutine = '/parent/routines/edit';

  /// Histoires de l'enfant actif, côté parent.
  static const String parentStories = '/parent/stories';

  /// Création d'une histoire, ou modification si une [Story] est passée
  /// dans `extra`.
  static const String editStory = '/parent/stories/edit';

  /// Réglages sensoriels.
  static const String settings = '/parent/settings';

  /// Progrès de l'enfant actif (graphiques et indicateurs).
  static const String progress = '/parent/progress';

  /// Thérapeutes de l'enfant actif (invitation par code, retrait).
  static const String therapists = '/parent/therapists';

  /// Écran parent « Accueil de l'enfant ».
  static const String homeLayout = '/parent/home-layout';

  /// « Qui es-tu ? » (appareil partagé).
  static const String whoAreYou = '/who';

  /// « C'est fini pour aujourd'hui » (contrôle parental).
  static const String timeUp = '/fini';
}

/// Les écrans sont des sous-routes de l'accueil : le bouton retour
/// ramène toujours l'enfant à l'accueil.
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
      // Appareil partagé : « Qui es-tu ? » à l'ouverture, avant l'accueil.
      if (state.matchedLocation == AppRoutes.home &&
          ref.read(settingsProvider).appareilPartage &&
          !ref.read(childChosenProvider)) {
        return AppRoutes.whoAreYou;
      }
      // Contrôle parental : temps de l'app fini → écran de fin ; espace
      // fermé (horaire, temps limite, routine) → retour à l'accueil.
      final location = state.matchedLocation;
      if (countsAsChildTime(location) && ref.read(appTimeUpProvider)) {
        return AppRoutes.timeUp;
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
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: 'communication',
            builder: (context, state) => const CommunicationScreen(),
          ),
          GoRoute(
            path: 'schedule',
            builder: (context, state) => const ScheduleScreen(),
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
                redirect: (context, state) =>
                    GameType.fromId(state.pathParameters['game'] ?? '') == null
                    ? AppRoutes.games
                    : null,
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
            builder: (context, state) => const StoriesListScreen(),
            routes: [
              GoRoute(
                path: ':story',
                builder: (context, state) =>
                    StoryReaderScreen(storyId: state.pathParameters['story']!),
              ),
            ],
          ),
          GoRoute(
            path: 'boards',
            builder: (context, state) => const BoardsScreen(),
            routes: [
              GoRoute(
                path: 'first-then',
                builder: (context, state) => const FirstThenScreen(),
              ),
              GoRoute(
                path: 'choice',
                builder: (context, state) => const ChoiceScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'stars',
            builder: (context, state) => const StarsScreen(),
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
            ],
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
                builder: (context, state) =>
                    const ParentSpace(child: ProgressScreen()),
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
                builder: (context, state) =>
                    const ParentSpace(child: StoriesManageScreen()),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => ParentSpace(
                      child: StoryEditorScreen(story: state.extra as Story?),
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
                path: 'choices',
                builder: (context, state) =>
                    const ParentSpace(child: ParentChoiceBoardsScreen()),
              ),
              GoRoute(
                path: 'settings',
                builder: (context, state) =>
                    const ParentSpace(child: SettingsScreen()),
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
