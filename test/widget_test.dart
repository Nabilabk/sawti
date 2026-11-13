import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/main.dart';

void main() {
  testWidgets("L'accueil affiche les deux cartes et le bouton parent", (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AutismApp()));

    expect(find.text('Parler'), findsOneWidget);
    expect(find.text('Ma journée'), findsOneWidget);
    expect(find.byTooltip('Espace parent'), findsOneWidget);
  });

  testWidgets('« Parler » ouvre le tableau de pictogrammes', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AutismApp()));

    await tester.tap(find.text('Parler'));
    await tester.pumpAndSettle();

    expect(find.text('manger'), findsOneWidget);
  });

  testWidgets("Bonne réponse au verrou : l'espace parent s'ouvre", (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AutismApp()));

    await tester.tap(find.byTooltip('Espace parent'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '${lockAnswer(tester)}');
    await tester.tap(find.text('Valider'));
    await tester.pumpAndSettle();

    expect(find.text('Parler'), findsNothing);
    expect(find.text('Espace parent'), findsOneWidget);
  });

  testWidgets("Mauvaise réponse au verrou : retour à l'écran enfant", (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AutismApp()));

    await tester.tap(find.byTooltip('Espace parent'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      '${lockAnswer(tester) + 1}',
    );
    await tester.tap(find.text('Valider'));
    await tester.pumpAndSettle();

    expect(find.text('Parler'), findsOneWidget);
    expect(find.text('Espace parent'), findsNothing);
  });
}

/// Lit la question du verrou (« 7 + 5 = ? ») et renvoie la bonne réponse.
int lockAnswer(WidgetTester tester) {
  final question = tester.widget<Text>(find.textContaining(' + ')).data!;
  final numbers = RegExp(r'\d+').allMatches(question);
  return numbers.map((match) => int.parse(match[0]!)).reduce((a, b) => a + b);
}
