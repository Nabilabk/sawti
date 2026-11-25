import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../therapist/therapist_home_screen.dart';
import 'auth_service.dart';
import 'login_screen.dart';
import 'parent_lock_dialog.dart';
import 'parent_home_screen.dart';

/// Espace parent : l'écran de connexion tant que personne n'est connecté,
/// puis l'accueil du parent, ou celui du thérapeute.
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
          data: (user) {
            if (user == null) return const LoginScreen();
            final role = ref.watch(userRoleProvider);
            return switch (role.value) {
              UserRole.therapist => const TherapistHomeScreen(),
              UserRole.parent => const FirstPinPrompt(
                child: ParentHomeScreen(),
              ),
              null => const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              ),
            };
          },
        );
  }
}
