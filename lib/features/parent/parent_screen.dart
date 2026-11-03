import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_service.dart';
import 'login_screen.dart';
import 'parent_home_screen.dart';

/// Espace parent : l'écran de connexion tant que personne n'est connecté.
class ParentScreen extends ConsumerWidget {
  const ParentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(authStateProvider)
        .when(
          loading: () =>
              const Scaffold(body: Center(child: CircularProgressIndicator())),
          error: (_, _) => const LoginScreen(),
          data: (user) =>
              user == null ? const LoginScreen() : const ParentHomeScreen(),
        );
  }
}
