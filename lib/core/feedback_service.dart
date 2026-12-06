import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../data/models/sensory_settings.dart';
import '../features/settings/settings_provider.dart';
import 'tts_service.dart';
import 'voice_player.dart';

/// Un son du parent rangé sur l'appareil : son contenu
/// (`data:audio/...;base64,...`) et le nom du fichier importé (vide : la
/// phrase a été enregistrée au micro). Rangé à part des réglages pour ne
/// pas réécrire le son à chaque changement de réglage.
class StoredAudio {
  const StoredAudio({this.data = '', this.name = ''});

  final String data;
  final String name;

  bool get isEmpty => data.isEmpty;
}

class StoredAudioNotifier extends Notifier<StoredAudio> {
  StoredAudioNotifier(this._key);

  final String _key;

  String get _nameKey => '${_key}_nom';

  @override
  StoredAudio build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return StoredAudio(
      data: prefs.getString(_key) ?? '',
      name: prefs.getString(_nameKey) ?? '',
    );
  }

  Future<void> save(String data, {String name = ''}) async {
    state = StoredAudio(data: data, name: name);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_key, data);
    await prefs.setString(_nameKey, name);
  }

  Future<void> remove() async {
    state = const StoredAudio();
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_key);
    await prefs.remove(_nameKey);
  }
}

/// La phrase d'encouragement du parent : enregistrée au micro ou importée.
final phraseVoiceProvider = NotifierProvider<StoredAudioNotifier, StoredAudio>(
  () => StoredAudioNotifier('phrase_reussite_voix'),
);

/// Le son de réussite importé par le parent (« Mon son »).
final customSoundProvider = NotifierProvider<StoredAudioNotifier, StoredAudio>(
  () => StoredAudioNotifier('son_reussite_perso'),
);

/// Limites d'un son importé : court et léger (il est rangé sur l'appareil).
class AudioLimits {
  const AudioLimits({required this.maxBytes, required this.maxDuration});

  final int maxBytes;
  final Duration maxDuration;

  /// Son de réussite : 6 s au plus.
  static const sound = AudioLimits(
    maxBytes: 500 * 1024,
    maxDuration: Duration(seconds: 6),
  );

  /// Phrase d'encouragement : 8 s au plus (enregistrée : 5 s au plus).
  static const phrase = AudioLimits(
    maxBytes: 500 * 1024,
    maxDuration: Duration(seconds: 8),
  );
}

/// Pourquoi un fichier audio a été refusé.
enum AudioImportError { tooLarge, tooLong, unreadable }

class AudioImportException implements Exception {
  const AudioImportException(this.error);

  final AudioImportError error;
}

/// Formats acceptés et leur type MIME.
const Map<String, String> _audioTypes = {
  'mp3': 'audio/mpeg',
  'wav': 'audio/wav',
  'm4a': 'audio/mp4',
  'aac': 'audio/aac',
  'ogg': 'audio/ogg',
};

/// Prépare [player] pour un son `data:` (sur téléphone, le lecteur ne lit
/// pas ces adresses : le son passe par un fichier temporaire).
Future<Duration?> _setDataSource(AudioPlayer player, String dataUri) async {
  if (kIsWeb) return player.setUrl(dataUri);
  final type = dataUri.substring(5, dataUri.indexOf(';'));
  final extension = _audioTypes.entries
      .firstWhere(
        (e) => e.value == type,
        orElse: () => _audioTypes.entries.first,
      )
      .key;
  final dir = await getTemporaryDirectory();
  final file = File(
    '${dir.path}/sawti_feedback_${dataUri.hashCode.toUnsigned(32)}.$extension',
  );
  if (!await file.exists()) {
    final bytes = base64Decode(dataUri.substring(dataUri.indexOf(',') + 1));
    await file.writeAsBytes(bytes, flush: true);
  }
  return player.setFilePath(file.path);
}

/// Les retours de réussite, au même endroit pour toute l'app : la phrase
/// d'encouragement, le son de réussite et la petite vibration, réglés par
/// le parent (Réglages sensoriels → « Retours de réussite »).
///
/// Toujours doux : rien si le son est coupé, sons joués sous le volume
/// choisi, vibration légère et seulement si le parent l'a activée.
class FeedbackService {
  FeedbackService(this._ref);

  final Ref _ref;

  /// Durée maximale d'attente de la voix (navigateur qui ne répond pas).
  static const Duration _voiceTimeout = Duration(seconds: 10);

  SensorySettings get _settings => _ref.read(settingsProvider);

  /// Grande réussite (fin de séance, d'activité) : vibration, phrase
  /// d'encouragement, puis son de réussite. Rend la main quand tout est
  /// fini.
  Future<void> celebrate(String language) async {
    vibrate();
    await sayEncouragement(language);
    await playSuccessSound();
  }

  /// Petite réussite (une bonne réponse) : vibration et son, sans phrase,
  /// quand l'écran dit déjà ce que l'enfant a réussi.
  Future<void> reward() async {
    vibrate();
    await playSuccessSound();
  }

  /// Dit « Bravo ! », « Super ! » ou la phrase du parent, et attend la fin.
  /// « Ma phrase » choisie mais absente : « Bravo ! ».
  Future<void> sayEncouragement(String language) async {
    final settings = _settings;
    if (!settings.sonActive) return;
    final voice = _ref.read(phraseVoiceProvider);
    final player = _ref.read(voicePlayerProvider);
    if (settings.phraseReussite == PhraseReussite.enregistree &&
        !voice.isEmpty &&
        await player.play(voice.data)) {
      await player.waitUntilDone(timeout: _voiceTimeout);
      return;
    }
    final tts = _ref.read(ttsServiceProvider);
    await tts.speak(phraseText(settings.phraseReussite), language);
    await tts.waitUntilDone().timeout(_voiceTimeout, onTimeout: () {});
  }

  /// Le texte de la phrase (« Ma phrase » retombe sur « Bravo ! »).
  static String phraseText(PhraseReussite phrase) => switch (phrase) {
    PhraseReussite.superbe => 'settings.phrase_super'.tr(),
    _ => 'settings.phrase_bravo'.tr(),
  };

  /// Joue le son de réussite choisi et attend sa fin. Rien si le son est
  /// coupé ou si le parent a choisi « Aucun ». « Mon son » sans fichier :
  /// les applaudissements.
  Future<void> playSuccessSound([SonReussite? sound]) async {
    final settings = _settings;
    final chosen = sound ?? settings.sonReussite;
    if (!settings.sonActive || chosen == SonReussite.aucun) return;
    final custom = _ref.read(customSoundProvider);
    final player = AudioPlayer();
    try {
      if (chosen == SonReussite.perso && !custom.isEmpty) {
        await _setDataSource(player, custom.data);
        // Son du parent : un peu plus bas, il n'est pas harmonisé.
        await player.setVolume(settings.volume * 0.8);
      } else if (chosen == SonReussite.clochette) {
        // Clochette : plus bas, elle est plus aiguë que les applaudissements.
        await player.setAsset('assets/sounds/success.wav');
        await player.setVolume(settings.volume * 0.6);
      } else {
        await player.setAsset('assets/sounds/applause.mp3');
        await player.setVolume(settings.volume);
      }
      // Jamais plus de 8 s, même si un fichier est plus long que prévu.
      await player.play().timeout(
        const Duration(seconds: 8),
        onTimeout: player.stop,
      );
    } catch (error) {
      debugPrint('Son de réussite impossible : $error');
    } finally {
      await player.dispose();
    }
  }

  /// Vibration légère si le parent l'a activée (sans effet sur le web).
  void vibrate() {
    if (!_settings.vibration || kIsWeb) return;
    unawaited(HapticFeedback.lightImpact());
  }

  /// Demande un fichier audio au parent (ordinateur ou téléphone) et le
  /// renvoie prêt à ranger, ou `null` s'il n'a rien choisi. Lève
  /// [AudioImportException] si le fichier est trop lourd, trop long ou
  /// illisible.
  static Future<StoredAudio?> pickAudio(AudioLimits limits) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: _audioTypes.keys.toList(),
    );
    if (file == null) return null;
    final size = await file.length();
    if (size != null && size > limits.maxBytes) {
      throw const AudioImportException(AudioImportError.tooLarge);
    }
    final type = _audioTypes[file.name.split('.').last.toLowerCase()];
    if (type == null) {
      throw const AudioImportException(AudioImportError.unreadable);
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > limits.maxBytes) {
      throw const AudioImportException(AudioImportError.tooLarge);
    }
    final data = 'data:$type;base64,${base64Encode(bytes)}';
    // Lit la durée du son : un son illisible ou trop long est refusé.
    final player = AudioPlayer();
    Duration? duration;
    try {
      duration = await _setDataSource(player, data);
    } catch (_) {
      throw const AudioImportException(AudioImportError.unreadable);
    } finally {
      await player.dispose();
    }
    if (duration != null && duration > limits.maxDuration) {
      throw const AudioImportException(AudioImportError.tooLong);
    }
    return StoredAudio(data: data, name: file.name);
  }
}

final feedbackServiceProvider = Provider<FeedbackService>(FeedbackService.new);
