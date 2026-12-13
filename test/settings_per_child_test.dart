import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/sensory_settings.dart';
import 'package:autism_app/data/repositories/child_repository.dart';
import 'package:autism_app/features/settings/settings_provider.dart';

/// L'enfant actif du test (remplace la liste venue de Firestore).
class _Current extends Notifier<String?> {
  @override
  String? build() => 'lina';
  void set(String? id) => state = id;
}

final _current = NotifierProvider<_Current, String?>(_Current.new);

class _NoSaved extends SelectedChildId {
  @override
  String? build() => null;
}

Future<ProviderContainer> _container(Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final instance = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(instance),
      selectedChildIdProvider.overrideWith(_NoSaved.new),
      selectedChildProvider.overrideWith((ref) {
        final id = ref.watch(_current);
        return id == null
            ? null
            : Child(id: id, firstName: id, age: 5, language: 'fr');
      }),
    ],
  );
  addTearDown(container.dispose);
  // Garde les réglages en vie entre deux lectures.
  container.listen(settingsProvider, (_, _) {});
  return container;
}

void main() {
  test("Chaque enfant garde ses réglages (balayage, Bonne nuit)", () async {
    final c = await _container({});
    c.read(settingsProvider.notifier)
      ..setBalayage(true)
      ..setBonneNuit(true)
      ..setHeureCoucher(2 * 60);
    expect(c.read(settingsProvider).balayage, isTrue);

    // L'autre enfant : réglages par défaut, rien d'activé.
    c.read(_current.notifier).set('adam');
    expect(c.read(settingsProvider).balayage, isFalse);
    expect(c.read(settingsProvider).bonneNuit, isFalse);

    // Retour au premier enfant : ses réglages sont toujours là.
    c.read(_current.notifier).set('lina');
    final lina = c.read(settingsProvider);
    expect(lina.balayage, isTrue);
    expect(lina.bonneNuit, isTrue);
    expect(lina.heureCoucher, 120);
  });

  test(
    "Les anciens réglages communs vont au premier enfant seulement",
    () async {
      final c = await _container({
        'sensory_settings': jsonEncode({'balayage': true, 'sonActive': false}),
      });
      expect(c.read(settingsProvider).balayage, isTrue);
      expect(c.read(settingsProvider).sonActive, isFalse);
      c.read(_current.notifier).set('adam');
      expect(c.read(settingsProvider).balayage, isFalse);
      expect(c.read(settingsProvider).sonActive, isTrue);
    },
  );

  test("L'appareil partagé vaut pour tous les enfants", () async {
    final c = await _container({});
    c.read(settingsProvider.notifier).setAppareilPartage(true);
    c.read(_current.notifier).set('adam');
    expect(c.read(settingsProvider).appareilPartage, isTrue);
  });

  test(
    "Le questionnaire d'un autre enfant ne change pas l'enfant actif",
    () async {
      final c = await _container({});
      c
          .read(settingsProvider.notifier)
          .replaceFor('adam', const SensorySettings(balayage: true));
      expect(c.read(settingsProvider).balayage, isFalse);
      c.read(_current.notifier).set('adam');
      expect(c.read(settingsProvider).balayage, isTrue);
    },
  );
}
