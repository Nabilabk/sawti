import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Synthèse vocale : une seule instance de FlutterTts pour toute l'app.
class TtsService {
  final FlutterTts _tts = FlutterTts();

  /// Vitesse de lecture (lente, pour bien comprendre).
  static const double speechRate = 0.4;

  /// Lit [texte] dans la [langue] demandée : `fr` (français) ou `ar` (arabe).
  Future<void> speak(String texte, String langue) async {
    await _tts.stop();
    await _tts.setLanguage(langue == 'ar' ? 'ar-SA' : 'fr-FR');
    await _tts.setSpeechRate(speechRate);
    await _tts.speak(texte);
  }

  Future<void> stop() => _tts.stop();
}

/// Donne toujours la même instance de [TtsService].
final ttsServiceProvider = Provider<TtsService>((ref) {
  final service = TtsService();
  ref.onDispose(service.stop);
  return service;
});