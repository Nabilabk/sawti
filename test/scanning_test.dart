import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/core/scanning.dart';
import 'package:autism_app/data/models/sensory_settings.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// Balayage : une carte à la fois, à la vitesse choisie par le parent.
void main() {
  test('Vitesse libre, ramenée entre 0,5 et 10 s', () {
    expect(SensorySettings.vitesseValide(1.7), 1.5);
    expect(SensorySettings.vitesseValide(0.1), 0.5);
    expect(SensorySettings.vitesseValide(42), 10);
    expect(
      SensorySettings.fromMap({'vitesseBalayage': 4.5}).vitesseBalayage,
      4.5,
    );
    // Anciens réglages (entiers) : toujours lus.
    expect(SensorySettings.fromMap({'vitesseBalayage': 3}).vitesseBalayage, 3);
    expect(SensorySettings.fromMap({}).vitesseBalayage, 2);
  });

  testWidgets('Les cartes s\'allument une par une, pas par ligne', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier)
      ..setBalayage(true)
      ..setVitesseBalayage(1.5);
    final chosen = <String>[];

    Widget card(String name) => ScanTarget(
      onSelect: () => chosen.add(name),
      child: SizedBox(width: 100, height: 100, child: Text(name)),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: ScanScope(
              child: Column(
                children: [
                  Row(children: [card('A'), card('B')]),
                  Row(children: [card('C'), card('D')]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    Set<String> lit() {
      final scope = tester.state<ScanScopeState>(find.byType(ScanScope));
      return {
        for (final t in scope.highlighted.value)
          (t.widget.child as SizedBox).child is Text
              ? ((t.widget.child as SizedBox).child! as Text).data!
              : '?',
      };
    }

    expect(lit(), {'A'});
    await tester.pump(const Duration(milliseconds: 1000));
    expect(lit(), {'A'}, reason: '1,5 s pas encore écoulées');
    await tester.pump(const Duration(milliseconds: 500));
    expect(lit(), {'B'});
    await tester.pump(const Duration(milliseconds: 1500));
    expect(lit(), {'C'});

    // Un appui n'importe où choisit la carte allumée.
    await tester.tapAt(const Offset(700, 500));
    await tester.pump();
    expect(chosen, ['C']);
    await tester.pump();
    expect(lit(), {'A'}, reason: 'le balayage recommence au début');
  });

  testWidgets('Choisir une carte qui ferme l\'écran ne plante pas', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier).setBalayage(true);
    final open = ValueNotifier(true);
    addTearDown(open.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: ValueListenableBuilder<bool>(
            valueListenable: open,
            builder: (context, isOpen, _) => isOpen
                ? Scaffold(
                    body: ScanScope(
                      child: Row(
                        children: [
                          for (final name in ['A', 'B'])
                            ScanTarget(
                              // Comme un bouton qui change d'écran.
                              onSelect: () => open.value = false,
                              child: SizedBox(
                                width: 100,
                                height: 100,
                                child: Text(name),
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                : const Scaffold(body: Text('Autre écran')),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tapAt(const Offset(400, 50));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Autre écran'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Le nuage du coin calme est balayé après les cartes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    container.read(settingsProvider.notifier)
      ..setBalayage(true)
      ..setVitesseBalayage(1);
    final chosen = <String>[];

    Widget box(String name) =>
        SizedBox(width: 100, height: 100, child: Text(name));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          // Comme le nuage : posé par-dessus l'écran, hors du ScanScope.
          builder: (context, child) => Stack(
            children: [
              child!,
              Positioned(
                right: 0,
                bottom: 0,
                child: ScanTarget(
                  global: true,
                  onSelect: () => chosen.add('nuage'),
                  child: box('nuage'),
                ),
              ),
            ],
          ),
          home: Scaffold(
            body: ScanScope(
              child: Row(
                children: [
                  for (final name in ['A', 'B'])
                    ScanTarget(
                      onSelect: () => chosen.add(name),
                      child: box(name),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    bool lit(String name) {
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(of: find.text(name), matching: find.byType(DecoratedBox))
            .first,
      );
      final border = (box.decoration as BoxDecoration).border as Border;
      return border.top.color == scanHighlightColor;
    }

    expect(lit('A'), isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(lit('B'), isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(lit('nuage'), isTrue);
    expect(lit('B'), isFalse);

    // Un appui sur l'écran choisit le nuage.
    await tester.tapAt(const Offset(150, 50));
    await tester.pump();
    expect(chosen, ['nuage']);

    // Le tour recommence par la première carte.
    await tester.pump();
    expect(lit('A'), isTrue);
    expect(lit('nuage'), isFalse);
  });
}
