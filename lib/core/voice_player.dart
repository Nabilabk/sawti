import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../data/models/pictogram.dart';
import '../features/settings/settings_provider.dart';
import 'audio_cache.dart';
import 'tts_service.dart';

/// Fait entendre un pictogramme : la voix enregistrée par le parent si
/// elle existe (darija, voix de maman…), sinon la synthèse vocale.
///
/// Respecte les réglages sensoriels : rien si le son est coupé, et le
/// volume choisi par le parent.
class VoicePlayer {
  VoicePlayer(this._ref);

  final Ref _ref;
  AudioPlayer? _player;

  AudioPlayer get _audio => _player ??= AudioPlayer();

  /// Dit le mot de [pictogram] en [language] (`fr` ou `ar`).
  Future<void> speakPictogram(Pictogram pictogram, String language) async {
    if (pictogram.hasVoice && await play(pictogram.audioUrl)) return;
    final label = language == 'ar' ? pictogram.labelAr : pictogram.labelFr;
    await _ref.read(ttsServiceProvider).speak(label, language);
  }

  /// Joue un son `data:audio/...;base64,...` ou `https://...`.
  /// Renvoie `false` si le son n'a pas pu être joué (la synthèse vocale
  /// prend alors le relais).
  Future<bool> play(String source) async {
    final settings = _ref.read(settingsProvider);
    if (!settings.sonActive) return true;
    try {
      await _ref.read(ttsServiceProvider).stop();
      final player = _audio;
      await player.stop();
      await player.setVolume(settings.volume);
      if (source.startsWith('data:')) {
        if (kIsWeb) {
          await player.setUrl(source);
        } else {
          await player.setFilePath(await _dataToFile(source));
        }
      } else if (kIsWeb) {
        // Sur le web : adresse `https://` ou `blob:` (enregistrement pas
        // encore validé), lue directement.
        await player.setUrl(source);
      } else {
        final local = await AudioCache.instance.localSource(source);
        local.startsWith('http')
            ? await player.setUrl(local)
            : await player.setFilePath(local);
      }
      // play() se termine à la fin du son : on ne l'attend pas.
      player.play();
      return true;
    } catch (error) {
      debugPrint('Voix enregistrée illisible : $error');
      return false;
    }
  }

  /// Joue un fichier local (réécoute d'un enregistrement pas encore validé).
  Future<bool> playFile(String path) async {
    if (kIsWeb) return play(path);
    try {
      final player = _audio;
      await player.stop();
      await player.setVolume(_ref.read(settingsProvider).volume);
      await player.setFilePath(path);
      player.play();
      return true;
    } catch (error) {
      debugPrint('Réécoute impossible : $error');
      return false;
    }
  }

  /// Lecteur à part pour les effets (clochette, applaudissements) : une
  /// voix qui commence ne les coupe pas.
  AudioPlayer? _effectsPlayer;
  AudioPlayer get _effects => _effectsPlayer ??= AudioPlayer();

  /// Applaudissements en fin de partie ou de routine.
  Future<void> playApplause() => _playEffect('assets/sounds/applause.wav', 0.6);

  /// Petite clochette de bonne réponse.
  Future<void> playSuccess() => _playEffect('assets/sounds/success.wav', 0.5);

  /// Page qui tourne, dans le lecteur d'histoires.
  Future<void> playPageTurn() =>
      _playEffect('assets/sounds/page_turn.wav', 0.7);

  /// Attend la fin de la voix en cours (voix enregistrée ou synthèse
  /// vocale). Rend la main tout de suite si rien n'est joué, et au plus
  /// tard après [timeout].
  Future<void> waitUntilDone({
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      final player = _player;
      if (player != null && player.playing) {
        await player.playerStateStream
            .firstWhere(
              (state) =>
                  !state.playing ||
                  state.processingState == ProcessingState.completed ||
                  state.processingState == ProcessingState.idle,
            )
            .timeout(timeout);
      }
      await _ref.read(ttsServiceProvider).waitUntilDone().timeout(timeout);
    } on TimeoutException {
      debugPrint('Voix trop longue : on continue.');
    }
  }

  /// Un son court du jeu des sons ([asset] de l'app) : volume doux, jamais
  /// plus de 70 % du volume choisi. Attend la fin du son ; un long son
  /// (la pluie) s'arrête après 6 s.
  Future<void> playGameSound(String asset) async {
    final settings = _ref.read(settingsProvider);
    if (!settings.sonActive) return;
    try {
      final player = _effects;
      await player.stop();
      await player.setVolume(settings.volume * 0.7);
      await player.setAsset(asset);
      await player.play().timeout(
        const Duration(seconds: 6),
        onTimeout: player.stop,
      );
    } catch (error) {
      debugPrint('Son du jeu impossible : $error');
    }
  }

  /// Rien si le son est coupé ; joué plus bas que le volume choisi, pour
  /// ne pas surprendre l'enfant.
  Future<void> _playEffect(String asset, double level) async {
    final settings = _ref.read(settingsProvider);
    if (!settings.sonActive) return;
    try {
      final player = _effects;
      await player.stop();
      await player.setVolume(settings.volume * level);
      await player.setAsset(asset);
      player.play();
    } catch (error) {
      debugPrint('Effet sonore impossible : $error');
    }
  }

  Future<void> stop() async {
    await _player?.stop();
    await _ref.read(ttsServiceProvider).stop();
  }

  /// Écrit le son dans un fichier temporaire (un par contenu, réutilisé),
  /// car le lecteur ne sait pas lire une adresse `data:` sur téléphone.
  static Future<String> _dataToFile(String dataUri) async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/sawti_voice_${dataUri.hashCode.toUnsigned(32)}.m4a',
    );
    if (!await file.exists()) {
      final bytes = base64Decode(dataUri.substring(dataUri.indexOf(',') + 1));
      await file.writeAsBytes(bytes, flush: true);
    }
    return file.path;
  }

  Future<void> dispose() async {
    await _player?.dispose();
    await _effectsPlayer?.dispose();
    _player = null;
    _effectsPlayer = null;
  }
}

/// Toujours la même instance de [VoicePlayer].
final voicePlayerProvider = Provider<VoicePlayer>((ref) {
  final player = VoicePlayer(ref);
  ref.onDispose(player.dispose);
  return player;
});
