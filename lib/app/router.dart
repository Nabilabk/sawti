import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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

/// Chemins de navigation de l'application.
class AppRoutes {
  AppRoutes._();

  /// Accueil enfant.
  static const String home = '/';

  /// Tableau de pictogrammes.
  static const String communication = '/communication';

  /// Espace parent.
  static const String parent = '/parent';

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
            path: 'parent',
            builder: (context, state) => const ParentScreen(),
            routes: [
              GoRoute(
                path: 'signup',
                builder: (context, state) => const SignupScreen(),
              ),
              GoRoute(
                path: 'pictograms',
                builder: (context, state) => const ChildPictogramsScreen(),
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (context, state) => const AddPictogramScreen(),
                  ),
                ],
              ),
              GoRoute(
                path: 'routines',
                builder: (context, state) => const RoutinesScreen(),
                routes: [
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) => RoutineEditorScreen(
                      routine: state.extra as Routine?,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'settings',
                builder: (context, state) => const SettingsScreen(),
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
