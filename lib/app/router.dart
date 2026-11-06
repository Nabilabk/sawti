import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/communication/communication_screen.dart';
import '../features/home/home_screen.dart';
import '../features/parent/parent_screen.dart';
import '../features/parent/signup_screen.dart';
import '../features/schedule/schedule_screen.dart';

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

  /// Inscription d'un parent.
  static const String signup = '/parent/signup';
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
            path: 'parent',
            builder: (context, state) => const ParentScreen(),
            routes: [
              GoRoute(
                path: 'signup',
                builder: (context, state) => const SignupScreen(),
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
