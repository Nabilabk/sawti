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

    expect(find.text('Tableau de pictogrammes'), findsOneWidget);
  });

  testWidgets("Le bouton parent ouvre l'espace parent", (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AutismApp()));

    await tester.tap(find.byTooltip('Espace parent'));
    await tester.pumpAndSettle();

    expect(find.text('Espace parent'), findsOneWidget);
  });
}
