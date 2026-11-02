import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/communication/communication_screen.dart';
import '../features/home/home_screen.dart';
import '../features/parent/add_pictogram_screen.dart';
import '../features/parent/child_pictograms_screen.dart';
import '../features/parent/parent_screen.dart';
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
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
