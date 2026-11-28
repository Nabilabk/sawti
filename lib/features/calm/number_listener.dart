import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Écoute l'enfant dire un nombre (reconnaissance vocale de l'appareil ou
/// du navigateur). Utilisé par le mode « Je répète » du comptage.
class NumberListener {
  final SpeechToText _speech = SpeechToText();
  bool? _available;

  /// `true` si l'appareil sait reconnaître la voix. Sinon, le comptage
  /// marche comme avant, avec le bouton « Suivant ».
  Future<bool> init() async {
    if (_available != null) return _available!;
    try {
      _available = await _speech.initialize(
        onError: (error) => debugPrint('Reconnaissance vocale : $error'),
      );
    } catch (error) {
      debugPrint('Reconnaissance vocale indisponible : $error');
      _available = false;
    }
    return _available!;
  }

  /// Écoute quelques secondes et renvoie le texte entendu (ou `null`).
  /// S'arrête dès qu'on entend le nombre [expected].
  Future<String?> listenOnce({
    required String language,
    required int expected,
  }) async {
    if (!await init()) return null;
    // Sur le web, l'écoute précédente peut ne pas être tout à fait finie :
    // on l'annule et on attend qu'elle se ferme (1 s au plus).
    await _waitClosed();

    final done = Completer<String?>();
    var heard = '';

    void finish() {
      if (!done.isCompleted) done.complete(heard.isEmpty ? null : heard);
    }

    final timeout = Timer(const Duration(seconds: 7), () {
      _speech.stop();
      finish();
    });

    Future<void> start() => _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: _locale(language),
        listenFor: const Duration(seconds: 6),
        pauseFor: const Duration(seconds: 2),
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
      onResult: (SpeechRecognitionResult result) {
        heard = result.recognizedWords;
        debugPrint('Reconnaissance vocale, entendu : "$heard"');
        if (result.finalResult || saidNumber(heard, expected, language)) {
          _speech.stop();
          finish();
        }
      },
    );

    try {
      await start();
    } catch (error) {
      // « recognition has already started » : on ferme et on réessaie
      // une fois.
      if ('$error'.contains('already started')) {
        await _speech.cancel();
        await Future<void>.delayed(const Duration(milliseconds: 600));
        try {
          await start();
        } catch (error) {
          debugPrint('Écoute impossible : $error');
          finish();
        }
      } else {
        debugPrint('Écoute impossible : $error');
        finish();
      }
    }
    final result = await done.future;
    timeout.cancel();
    return result;
  }

  /// Annule une écoute encore ouverte et attend qu'elle se ferme.
  Future<void> _waitClosed() async {
    if (!_speech.isListening) return;
    await _speech.cancel();
    for (var i = 0; i < 10 && _speech.isListening; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  /// Langue de l'écoute : `fr-FR` sur le web (format du navigateur),
  /// `fr_FR` sur Android.
  static String _locale(String language) {
    final id = language == 'ar' ? 'ar_MA' : 'fr_FR';
    return kIsWeb ? id.replaceAll('_', '-') : id;
  }

  Future<void> stop() async {
    if (_speech.isListening) await _speech.stop();
  }
}

/// Une seule instance pour toute l'app.
final numberListenerProvider = Provider<NumberListener>((ref) {
  final listener = NumberListener();
  ref.onDispose(listener.stop);
  return listener;
});

/// Façons acceptées de dire chaque nombre (déjà « normalisées » : sans
/// accents, sans voyelles arabes, ة → ه, أ/إ/آ → ا). En arabe : arabe
/// standard et darija.
const Map<int, List<String>> _french = {
  1: ['un', 'une', 'hein'],
  2: ['deux', 'de', 'eux'],
  3: ['trois', 'troi', 'toi'],
  4: ['quatre', 'catre', 'cat'],
  5: ['cinq', 'cinque', 'saint', 'sain', 'sein'],
  6: ['six', 'si', 'scie', 'cis'],
  7: ['sept', 'set', 'cette'],
  8: ['huit', 'wi'],
  9: ['neuf'],
  10: ['dix', 'dis'],
};

const Map<int, List<String>> _arabic = {
  1: ['واحد', 'وحده', 'وحد', 'wahed', 'wahd'],
  2: [
    'اثنان',
    'اثنين',
    'اتنين',
    'ثنين',
    'جوج',
    'زوج',
    'jouj',
    'jooj',
    'zouj',
    'tnin',
  ],
  3: [
    'ثلاثه', 'تلاته', 'ثلاث', 'تلات', 'tlata', 'tlat', 'thalatha',
    // Edge entend souvent « tower » quand on dit « تلاتة ».
    'tower',
  ],
  4: ['اربعه', 'ربعه', 'اربع', 'ربع', 'rb3a', 'rab3a', 'arba3a', 'reb3a'],
  5: ['خمسه', 'خمس', 'khamsa', '5amsa'],
  6: ['سته', 'ست', 'setta', 'sitta'],
  7: ['سبعه', 'سبع', 'seb3a', 'sab3a'],
  8: ['ثمانيه', 'ثمنيه', 'تمنيه', 'ثمان', 'تمن', 'tmnya', 'tmanya', 'thamanya'],
  9: ['تسعه', 'تسع', 'تسعود', 'tes3oud', 'tes3a', 'tis3a'],
  10: ['عشره', 'عشر', '3achra', 'achra', 'ashra'],
};

/// Met le texte sous une forme simple à comparer.
String _normalize(String text) {
  var t = text.toLowerCase();
  const accents = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'ô': 'o',
    'ö': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'œ': 'oe',
  };
  accents.forEach((from, to) => t = t.replaceAll(from, to));
  // Arabe : sans voyelles ni tatweel, lettres simplifiées.
  t = t.replaceAll(RegExp('[\u064B-\u0652\u0640]'), '');
  t = t
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي');
  // Chiffres arabes (٣) → chiffres occidentaux (3).
  const indic = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(indic[i], '$i');
  }
  return t;
}

/// `true` si [heard] contient le nombre [n], en chiffres ou en mots.
bool saidNumber(String heard, int n, String language) {
  final text = _normalize(heard);
  final words = text
      .split(RegExp(r'[^a-z0-9\u0600-\u06FF]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.contains('$n')) return true;
  if (language == 'ar') {
    // En arabe, le nombre peut être collé à un mot (« و » devant…).
    return (_arabic[n] ?? const []).any(text.contains);
  }
  return (_french[n] ?? const []).any(words.contains);
}
