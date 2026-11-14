import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets/offline_banner.dart';
import '../data/models/routine.dart';
import '../features/communication/communication_screen.dart';
import '../features/home/home_screen.dart';
import '../features/parent/add_pictogram_screen.dart';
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
  
  /// Mes étoiles (autocollants).
  static const String stars = '/stars';

  /// Inscription d'un parent.
  static const String signup = '/parent/signup';

  /// Pictogrammes de l'enfant actif.
  static const String pictograms = '/parent/pictograms';

  /// Ajout d'un pictogramme avec une photo.
  static const String addPictogram = '/parent/pictograms/add';

  /// Routines de l'enfant actif.
  static const String routines = '/parent/routines';

  /// Création d'une routine, ou modification si une [Routine] est passée
  /// dans `extra`.
  static const String editRoutine = '/parent/routines/edit';

  /// Réglages sensoriels.
  static const String settings = '/parent/settings';

  /// Progrès de l'enfant actif (graphiques et indicateurs).
  static const String progress = '/parent/progress';

  /// Thérapeutes de l'enfant actif (invitation par code, retrait).
  static const String therapists = '/parent/therapists';
}

/// Les écrans sont des sous-routes de l'accueil : le bouton retour
/// ramène toujours l'enfant à l'accueil.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: [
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
          ),
          GoRoute(
            path: 'stars',
            builder: (context, state) => const StarsScreen(),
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
                    builder: (context, state) =>
                        const ParentSpace(child: AddPictogramScreen()),
                  ),
                ],
              ),
              GoRoute(
                path: 'therapists',
                builder: (context, state) =>
                    const ParentSpace(child: TherapistsScreen()),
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
