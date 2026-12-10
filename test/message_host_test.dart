import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:autism_app/core/current_path.dart';
import 'package:autism_app/data/repositories/message_repository.dart';
import 'package:autism_app/features/messages/message_host.dart';

void main() {
  testWidgets("Démarrage : MessageHost est construit avant le premier écran", (
    tester,
  ) async {
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const Text('accueil'))],
    );
    addTearDown(router.dispose);
    expect(router.currentPath, isNull);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          selectedChildKeyProvider.overrideWithValue(null),
          unreadMessagesProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          // Comme dans main.dart : au-dessus du navigateur.
          builder: (context, child) =>
              MessageHost(router: router, child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('accueil'), findsOneWidget);
    expect(router.currentPath, '/');
  });
}
