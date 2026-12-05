import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../features/settings/settings_provider.dart';
import 'voice_engine.dart';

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
      // Le navigateur refuse de parler avant le premier clic de
      // l'utilisateur : on garde la phrase et on la dira à ce clic.
      final current = _current;
      if (kIsWeb && current != null && '$message'.contains('not-allowed')) {
        _replayOnFirstTap(current);
      }
      _finished();
    });
  }

  final Ref _ref;
  final FlutterTts _tts = FlutterTts();

  /// Android : le moteur vocal qui sait lire chaque langue.
  late final VoiceEngineSelector _engines = VoiceEngineSelector(
    FlutterTtsEngines(_tts),
  );

  /// Numéro de la dernière phrase demandée : une phrase plus récente, arrivée
  /// pendant un changement de moteur, remplace la précédente.
  int _request = 0;

  static bool get _hasEngines =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Le téléphone a-t-il une voix pour [langue] ? Revérifie tout (une voix
  /// vient peut-être d'être installée).
  Future<bool> hasVoice(String langue) async {
    if (!_hasEngines) return true;
    try {
      await waitUntilDone();
      return await _engines.prepare(langue, refresh: true);
    } catch (error) {
      debugPrint('Moteurs vocaux illisibles : $error');
      return true;
    }
  }

  /// Une phrase est en cours de lecture.
  bool _speaking = false;

  /// Terminé à la fin (ou à l'échec) de la phrase en cours.
  Completer<void>? _done;

  /// Texte qui attend la fin de la phrase en cours (web).
  ({String text, String language})? _pending;

  /// Phrase en cours de lecture.
  ({String text, String language})? _current;

  /// Phrase refusée par le navigateur, dite au premier clic.
  ({String text, String language})? _blocked;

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
    _current = (text: texte, language: langue);
    _watchdog?.cancel();
    _watchdog = Timer(
      Duration(milliseconds: 4000 + texte.length * 150),
      _finished,
    );
    final request = ++_request;
    try {
      if (_hasEngines) {
        final ready = await _engines.prepare(langue);
        if (request != _request) return;
        if (!ready) {
          debugPrint('Aucune voix installée pour « $langue ».');
          _finished();
          return;
        }
      }
      await _tts.setLanguage(VoiceEngineSelector.locale(langue));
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
    _current = null;
    final done = _done;
    _done = null;
    if (done != null && !done.isCompleted) done.complete();
    final next = _pending;
    _pending = null;
    if (next != null) unawaited(_say(next.text, next.language));
  }

  /// Garde [phrase] et la dit dès que l'utilisateur touche la page.
  void _replayOnFirstTap(({String text, String language}) phrase) {
    final waiting = _blocked != null;
    _blocked = phrase;
    if (waiting) return;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onFirstTap);
  }

  void _onFirstTap(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onFirstTap);
    final phrase = _blocked;
    _blocked = null;
    if (phrase != null) unawaited(speak(phrase.text, phrase.language));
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
    // Une phrase qui attendait son moteur ne sera pas dite.
    _request++;
    await _tts.stop();
    if (_speaking) _finished();
  }
}

/// Le téléphone a-t-il une voix dans cette langue (`fr` ou `ar`) ?
final voiceAvailableProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, language) => ref.watch(ttsServiceProvider).hasVoice(language),
);

/// Donne toujours la même instance de [TtsService].
final ttsServiceProvider = Provider<TtsService>((ref) {
  final service = TtsService(ref);
  ref.onDispose(service.stop);
  return service;
});
