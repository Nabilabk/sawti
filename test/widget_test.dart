import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/features/parent/lock/parent_lock_button.dart';
import 'package:autism_app/main.dart';

void main() {
  testWidgets("L'accueil affiche les deux cartes et le bouton parent", (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AutismApp()));

    expect(find.text('Parler'), findsOneWidget);
    expect(find.text('Ma journée'), findsOneWidget);
    expect(find.byType(ParentLockButton), findsOneWidget);
  });

  testWidgets('« Parler » ouvre le tableau de pictogrammes', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: AutismApp()));

    await tester.tap(find.text('Parler'));
    await tester.pumpAndSettle();

    expect(find.text('manger'), findsOneWidget);
  });
}

