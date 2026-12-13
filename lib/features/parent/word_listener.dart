import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Écoute le parent dire des mots (reconnaissance vocale de l'appareil ou
/// du navigateur), pour ajouter des pictogrammes par la voix.
class WordListener {
  /// Le plugin n'a qu'un seul moteur, partagé avec « Je répète » du
  /// comptage : ses fonctions `onError` et `onStatus` restent celles du
  /// premier qui l'a ouvert. La fin de l'écoute est donc surveillée ici.
  final SpeechToText _speech = SpeechToText();

  static const Duration _listenFor = Duration(seconds: 20);
  static const Duration _pauseFor = Duration(seconds: 3);
  static const Duration _tick = Duration(milliseconds: 250);

  /// Change à chaque écoute : la précédente s'arrête.
  int _session = 0;

  /// `false` si l'appareil ne sait pas reconnaître la voix ou si le micro
  /// est refusé. Réessayé à chaque fois : le parent peut l'autoriser.
  Future<bool> init() async {
    try {
      return await _speech.initialize(
        onError: (error) => debugPrint('Reconnaissance vocale : $error'),
      );
    } catch (error) {
      debugPrint('Reconnaissance vocale indisponible : $error');
      return false;
    }
  }

  /// Écoute jusqu'à un silence, un appel à [stop] ou 20 secondes, et
  /// renvoie ce qui a été entendu (vide si rien). [onPartial] reçoit le
  /// texte au fur et à mesure.
  Future<String> listen({
    required String language,
    required ValueChanged<String> onPartial,
  }) async {
    final session = ++_session;
    if (_speech.isListening) {
      await _speech.cancel();
      await Future<void>.delayed(_tick);
    }
    var heard = '';
    var finished = false;
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: await _localeId(language),
        listenFor: _listenFor,
        pauseFor: _pauseFor,
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
      onResult: (SpeechRecognitionResult result) {
        if (session != _session) return;
        heard = result.recognizedWords;
        finished = result.finalResult;
        onPartial(heard);
      },
    );

    final clock = Stopwatch()..start();
    var silent = 0;
    while (!finished && session == _session) {
      await Future<void>.delayed(_tick);
      // L'écoute met un moment à s'ouvrir ; une fois fermée, le texte
      // final peut encore arriver.
      if (clock.elapsed > const Duration(seconds: 2) && !_speech.isListening) {
        silent++;
        if (silent >= 4) break;
      }
      if (clock.elapsed > _listenFor + const Duration(seconds: 3)) {
        await _speech.stop();
        break;
      }
    }
    return session == _session ? heard : '';
  }

  /// Le parent a fini de parler : le texte entendu est gardé.
  Future<void> stop() async {
    if (_speech.isListening) await _speech.stop();
  }

  /// Abandonne l'écoute (l'écran se ferme).
  Future<void> cancel() async {
    _session++;
    if (_speech.isListening) await _speech.cancel();
  }

  /// La voix installée la plus proche : `fr_FR` ou `ar_MA`, sinon une
  /// autre variante de la langue.
  Future<String> _localeId(String language) async {
    final wanted = language == 'ar' ? 'ar_MA' : 'fr_FR';
    final fallback = kIsWeb ? wanted.replaceAll('_', '-') : wanted;
    try {
      final ids = [
        for (final locale in await _speech.locales()) locale.localeId,
      ];
      String same(String id) => id.replaceAll('-', '_');
      return ids.where((id) => same(id) == wanted).firstOrNull ??
          ids.where((id) => same(id).startsWith('${language}_')).firstOrNull ??
          fallback;
    } catch (_) {
      return fallback;
    }
  }
}

final wordListenerProvider = Provider<WordListener>((ref) {
  final listener = WordListener();
  ref.onDispose(listener.cancel);
  return listener;
});
