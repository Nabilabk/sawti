import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Ce que le choix du moteur demande à la synthèse vocale du téléphone
/// (remplacé par une fausse version dans les tests).
abstract class VoiceEngines {
  /// Les moteurs installés (noms de paquets Android).
  Future<List<String>> installed();

  /// Le moteur préféré, choisi dans les réglages du téléphone.
  Future<String?> preferred();

  /// Passe au moteur [engine].
  Future<void> use(String engine);

  /// Le moteur en cours a-t-il une voix pour [locale] (`ar-SA`) ?
  Future<bool> supports(String locale);
}

/// Les moteurs du téléphone, avec flutter_tts (Android).
class FlutterTtsEngines implements VoiceEngines {
  FlutterTtsEngines(this._tts);

  final FlutterTts _tts;

  /// Un moteur qui ne démarre pas ne doit pas bloquer la voix.
  static const Duration _startTimeout = Duration(seconds: 10);

  @override
  Future<List<String>> installed() async {
    final engines = await _tts.getEngines;
    return engines is List ? engines.whereType<String>().toList() : const [];
  }

  @override
  Future<String?> preferred() async {
    final engine = await _tts.getDefaultEngine;
    return engine is String ? engine : null;
  }

  @override
  Future<void> use(String engine) async {
    await _tts.stop();
    await _tts.setEngine(engine).timeout(_startTimeout);
  }

  @override
  Future<bool> supports(String locale) async {
    final available = await _tts.isLanguageAvailable(locale);
    return available == true || available == 1;
  }
}

/// Choisit, pour chaque langue, un moteur vocal qui sait la lire.
///
/// Le moteur préféré du téléphone passe toujours en premier ; un autre
/// moteur installé ne sert que pour une langue que le préféré ne lit pas
/// (par exemple : Huawei pour le français, eSpeak NG pour l'arabe).
class VoiceEngineSelector {
  VoiceEngineSelector(this._engines);

  final VoiceEngines _engines;

  /// Langue → moteur trouvé (vide : le moteur du téléphone, sans nom).
  final Map<String, String> _found = {};

  /// Langues sans voix, avec les moteurs déjà essayés : on ne réessaie pas
  /// à chaque mot, seulement si un moteur est ajouté.
  final Map<String, Set<String>> _missing = {};

  /// Moteurs qui n'ont pas démarré.
  final Set<String> _broken = {};

  /// Moteur en cours (`null` : celui du téléphone, pas encore nommé).
  String? _current;

  /// Un seul changement de moteur à la fois.
  Future<void> _queue = Future.value();

  static String locale(String language) => language == 'ar' ? 'ar-SA' : 'fr-FR';

  /// Prépare le moteur pour [language]. Renvoie `false` si aucun moteur
  /// installé ne la lit. [refresh] : tout revérifier (une voix vient
  /// peut-être d'être installée).
  Future<bool> prepare(String language, {bool refresh = false}) {
    final result = _queue.then((_) => _prepare(language, refresh));
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<bool> _prepare(String language, bool refresh) async {
    if (refresh) {
      _found.clear();
      _missing.clear();
      _broken.clear();
    }
    final known = _found[language];
    if (known != null) return known.isEmpty || await _switchTo(known);

    final wanted = locale(language);
    final installed = await _engines.installed();
    final tried = _missing[language];
    if (tried != null && setEquals(tried, installed.toSet())) return false;

    final preferred = await _engines.preferred();
    if (installed.isEmpty || preferred == null || preferred.isEmpty) {
      // Téléphone qui ne dit pas ses moteurs : on garde celui en cours.
      final ok = await _engines.supports(wanted);
      if (ok) _found[language] = '';
      return ok;
    }
    _current ??= preferred;

    final previous = _current;
    for (final engine in {preferred, ...installed}) {
      if (!await _switchTo(engine)) continue;
      if (await _engines.supports(wanted)) {
        _found[language] = engine;
        return true;
      }
    }
    if (previous != null) await _switchTo(previous);
    _missing[language] = installed.toSet();
    return false;
  }

  Future<bool> _switchTo(String engine) async {
    if (engine == _current) return true;
    if (_broken.contains(engine)) return false;
    try {
      await _engines.use(engine);
      _current = engine;
      return true;
    } catch (error) {
      debugPrint('Moteur vocal $engine indisponible : $error');
      _broken.add(engine);
      // Le moteur en cours n'est plus connu : il sera redemandé.
      _current = null;
      return false;
    }
  }
}
