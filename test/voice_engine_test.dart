import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/core/voice_engine.dart';

class _FakeEngines implements VoiceEngines {
  _FakeEngines(this.voices, {this.favorite = 'huawei'}) : current = favorite;

  /// Moteur → langues lues.
  final Map<String, Set<String>> voices;
  final String favorite;
  final Set<String> broken = {};
  String current;
  int switches = 0;

  @override
  Future<List<String>> installed() async => voices.keys.toList();

  @override
  Future<String?> preferred() async => favorite;

  @override
  Future<void> use(String engine) async {
    if (broken.contains(engine)) throw StateError('ne démarre pas');
    switches++;
    current = engine;
  }

  @override
  Future<bool> supports(String locale) async =>
      voices[current]!.contains(locale);
}

void main() {
  test('Huawei pour le français, eSpeak pour l’arabe', () async {
    final engines = _FakeEngines({
      'huawei': {'fr-FR'},
      'espeak': {'fr-FR', 'ar-SA'},
    });
    final selector = VoiceEngineSelector(engines);

    expect(await selector.prepare('fr'), isTrue);
    expect(engines.current, 'huawei');
    expect(engines.switches, 0);

    expect(await selector.prepare('ar'), isTrue);
    expect(engines.current, 'espeak');

    // Retour au français : la voix préférée, pas eSpeak.
    expect(await selector.prepare('fr'), isTrue);
    expect(engines.current, 'huawei');

    // Même langue : pas de changement inutile.
    final switches = engines.switches;
    await selector.prepare('fr');
    expect(engines.switches, switches);
  });

  test('arabe demandé en premier, puis français : moteur préféré', () async {
    final engines = _FakeEngines({
      'huawei': {'fr-FR'},
      'espeak': {'fr-FR', 'ar-SA'},
    });
    final selector = VoiceEngineSelector(engines);
    expect(await selector.prepare('ar'), isTrue);
    expect(await selector.prepare('fr'), isTrue);
    expect(engines.current, 'huawei');
  });

  test('pas de voix arabe, puis eSpeak installé', () async {
    final engines = _FakeEngines({
      'huawei': {'fr-FR'},
    });
    final selector = VoiceEngineSelector(engines);
    expect(await selector.prepare('ar'), isFalse);
    expect(await selector.prepare('fr'), isTrue);

    engines.voices['espeak'] = {'ar-SA'};
    expect(await selector.prepare('ar'), isTrue);
    expect(engines.current, 'espeak');
  });

  test('voix téléchargée dans le même moteur : trouvée avec refresh', () async {
    final engines = _FakeEngines({
      'huawei': {'fr-FR'},
    });
    final selector = VoiceEngineSelector(engines);
    expect(await selector.prepare('ar'), isFalse);
    engines.voices['huawei'] = {'fr-FR', 'ar-SA'};
    expect(await selector.prepare('ar'), isFalse);
    expect(await selector.prepare('ar', refresh: true), isTrue);
  });

  test('un moteur qui ne démarre pas ne bloque pas le français', () async {
    final engines = _FakeEngines({
      'huawei': {'fr-FR'},
      'casse': {'ar-SA'},
    })..broken.add('casse');
    final selector = VoiceEngineSelector(engines);
    expect(await selector.prepare('ar'), isFalse);
    expect(await selector.prepare('fr'), isTrue);
    expect(engines.current, 'huawei');
  });

  test('deux demandes en même temps passent l’une après l’autre', () async {
    final engines = _FakeEngines({
      'huawei': {'fr-FR'},
      'espeak': {'ar-SA'},
    });
    final selector = VoiceEngineSelector(engines);
    final results = await Future.wait([
      selector.prepare('ar'),
      selector.prepare('fr'),
    ]);
    expect(results, [true, true]);
    expect(engines.current, 'huawei');
  });
}
