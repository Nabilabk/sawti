
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_service.dart';
import 'login_screen.dart';

/// Espace parent : l'écran de connexion tant que personne n'est connecté.
class ParentScreen extends ConsumerWidget {
  const ParentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(authStateProvider).when(
          loading: () => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          error: (_, _) => const LoginScreen(),
          data: (user) =>
              user == null ? const LoginScreen() : const _ParentHome(),
        );
  }
}

class _ParentHome extends ConsumerWidget {
  const _ParentHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parent = ref.watch(currentParentProvider).value;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('parent.title'.tr()),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  parent == null
                      ? 'parent.greeting'.tr()
                      : '${'parent.greeting'.tr()} ${parent.name}',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium,
                ),
                if (parent != null) ...[
                  const SizedBox(height: 8),
                  Text(parent.email, textAlign: TextAlign.center),
                ],
                const SizedBox(height: 32),
                OutlinedButton(
                  onPressed: () =>
                      ref.read(authServiceProvider).signOut(),
                  child: Text('parent.logout'.tr()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
