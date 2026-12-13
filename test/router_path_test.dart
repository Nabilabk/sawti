import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:autism_app/app/router.dart';

void main() {
  test("Avant le premier écran, le chemin est vide (pas d'erreur)", () {
    // Comme au tout premier affichage de l'app : aucun écran encore ouvert.
    final router = GoRouter(
      routes: [GoRoute(path: '/', builder: (_, _) => const SizedBox())],
    );
    addTearDown(router.dispose);
    expect(router.routerDelegate.currentConfiguration.isEmpty, isTrue);
    // L'ancienne lecture plantait : « Bad state: No element ».
    expect(() => router.state, throwsStateError);
    expect(router.currentPath, '');
  });
}
