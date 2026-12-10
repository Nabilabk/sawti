import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../settings/settings_provider.dart';
import 'music_data.dart';

/// Joue les instruments du coin musique : un lecteur par son, chargé
/// une fois, pour que la note parte dès l'appui (et que deux notes
/// puissent se chevaucher). Volume doux : jamais plus de 60 % du volume
/// choisi par le parent. Rien si le son est coupé.
class MusicPlayer {
  MusicPlayer(this._ref);

  final Ref _ref;
  final Map<String, AudioPlayer> _players = {};

  /// Plafond du volume, pour ne jamais surprendre l'enfant.
  static const double maxLevel = 0.6;

  Future<AudioPlayer?> _player(String asset) async {
    final existing = _players[asset];
    if (existing != null) return existing;
    final player = AudioPlayer();
    _players[asset] = player;
    try {
      await player.setAsset(asset);
      return player;
    } catch (error) {
      debugPrint('Son de musique impossible : $error');
      return null;
    }
  }

  /// Charge à l'avance les sons de [instrument] (rien si le son est
  /// coupé).
  Future<void> preload(Instrument instrument) async {
    if (!_ref.read(settingsProvider).sonActive) return;
    for (var i = 0; i < instrument.soundCount; i++) {
      await _player(instrument.asset(i));
    }
  }

  /// Joue le son n° [index] de [instrument].
  Future<void> play(Instrument instrument, int index) =>
      _play(instrument.asset(index));

  Future<void> _play(String asset) async {
    final settings = _ref.read(settingsProvider);
    if (!settings.sonActive) return;
    final player = await _player(asset);
    if (player == null) return;
    try {
      await player.setVolume(settings.volume * maxLevel);
      await player.seek(Duration.zero);
      // Pas d'attente : play() ne se termine qu'à la fin du son.
      player.play().ignore();
    } catch (error) {
      debugPrint('Note impossible : $error');
    }
  }

  Future<void> dispose() async {
    final players = [..._players.values];
    _players.clear();
    for (final player in players) {
      try {
        await player.dispose();
      } catch (error) {
        debugPrint('Fermeture du son impossible : $error');
      }
    }
  }
}

/// Un lecteur par écran du coin musique (fermé en le quittant).
final musicPlayerProvider = Provider.autoDispose<MusicPlayer>((ref) {
  final player = MusicPlayer(ref);
  ref.onDispose(player.dispose);
  return player;
});
