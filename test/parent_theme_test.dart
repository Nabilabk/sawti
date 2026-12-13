import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/app/parent_theme.dart';

/// Les puces de l'espace parent : texte foncé sur la puce blanche, blanc
/// sur la puce choisie (foncée). Avant, le texte des puces non choisies
/// était blanc sur blanc (fiche d'urgence, réglages sensoriels…).
void main() {
  testWidgets('Le texte des puces se voit, choisies ou non', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ParentTheme.light,
        home: Scaffold(
          body: Column(
            children: [
              FilterChip(
                label: const Text('non'),
                selected: false,
                onSelected: (_) {},
              ),
              FilterChip(
                label: const Text('oui'),
                selected: true,
                onSelected: (_) {},
              ),
              ChoiceChip(
                label: const Text('choix'),
                selected: false,
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    Color? color(String text) =>
        DefaultTextStyle.of(tester.element(find.text(text))).style.color;
    expect(color('non'), ParentColors.text);
    expect(color('choix'), ParentColors.text);
    expect(color('oui'), Colors.white);
  });
}
