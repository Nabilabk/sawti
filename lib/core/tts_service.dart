import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../features/settings/settings_provider.dart';

/// Synthèse vocale : une seule instance de FlutterTts pour toute l'app.
///
/// Sur le web, couper une phrase en cours (`speechSynthesis.cancel()`)
/// déclenche un `SpeechSynthesisErrorEvent`, et le mot suivant est parfois
/// ignoré. On ne coupe donc jamais sur le web : le nouveau texte attend la
/// fin de la phrase en cours (seul le dernier texte demandé est gardé).
class TtsService {
  TtsService(this._ref) {
    _tts.setCompletionHandler(_finished);
    _tts.setCancelHandler(_finished);
    _tts.setErrorHandler((message) {
      debugPrint('Synthèse vocale : $message');
      _finished();
    });
  }

  final Ref _ref;
  final FlutterTts _tts = FlutterTts();

  /// Une phrase est en cours de lecture.
  bool _speaking = false;

  /// Terminé à la fin (ou à l'échec) de la phrase en cours.
  Completer<void>? _done;

  /// Texte qui attend la fin de la phrase en cours (web).
  ({String text, String language})? _pending;

  /// Filet de sécurité : si le navigateur ne signale jamais la fin d'une
  /// phrase, la voix n'est pas bloquée pour toujours.
  Timer? _watchdog;

  /// Lit [texte] dans la [langue] demandée : `fr` (français) ou `ar` (arabe).
  /// Ne dit rien si le parent a coupé le son dans les réglages sensoriels.
  Future<void> speak(String texte, String langue) async {
    if (texte.trim().isEmpty) return;
    final settings = _ref.read(settingsProvider);
    if (!settings.sonActive) return;

    if (kIsWeb) {
      if (_speaking) {
        _pending = (text: texte, language: langue);
        return;
      }
    } else {
      await _tts.stop();
    }
    await _say(texte, langue);
  }

  Future<void> _say(String texte, String langue) async {
    final settings = _ref.read(settingsProvider);
    _speaking = true;
    _watchdog?.cancel();
    _watchdog = Timer(
      Duration(milliseconds: 4000 + texte.length * 150),
      _finished,
    );
    try {
      await _tts.setLanguage(langue == 'ar' ? 'ar-SA' : 'fr-FR');
      // Android double la vitesse reçue (0.5 = normal), le web non (1.0 =
      // normal) : sans cette correction, la voix est au ralenti sur le web.
      await _tts.setSpeechRate(
        kIsWeb ? settings.vitesseVoix.rate * 2 : settings.vitesseVoix.rate,
      );
      await _tts.setVolume(settings.volume);
      await _tts.speak(texte);
    } catch (error) {
      debugPrint('Synthèse vocale impossible : $error');
      _finished();
    }
  }

  /// Fin (ou échec) de la phrase en cours : lit le texte en attente.
  void _finished() {
    _watchdog?.cancel();
    _speaking = false;
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete();
    final next = _pending;
    _pending = null;
    if (next != null) unawaited(_say(next.text, next.language));
  }

  /// Attend que la synthèse vocale se taise (phrase en cours, puis celle
  /// qui attendait son tour sur le web). Rend la main tout de suite si
  /// elle ne parle pas.
  Future<void> waitUntilDone() async {
    while (_speaking) {
      await (_done ??= Completer<void>()).future;
    }
  }

  /// Arrête la voix. Sur le web, seul le texte en attente est oublié (voir
  /// la note de la classe).
  Future<void> stop() async {
    _pending = null;
    if (kIsWeb) return;
    await _tts.stop();
  }
}

/// Donne toujours la même instance de [TtsService].
final ttsServiceProvider = Provider<TtsService>((ref) {
  final service = TtsService(ref);
  ref.onDispose(service.stop);
  return service;
});
