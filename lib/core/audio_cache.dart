import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Cache des fichiers audio (voix enregistrées par le parent) : une fois
/// téléchargés, ils restent sur l'appareil et se jouent sans Internet.
///
/// Exemple avec just_audio :
/// ```dart
/// final source = await AudioCache.instance.localSource(pictogram.audioUrl);
/// source.startsWith('http')
///     ? await player.setUrl(source)
///     : await player.setFilePath(source);
/// ```
class AudioCache {
  AudioCache._();

  static final AudioCache instance = AudioCache._();

  /// Les voix sont gardées 60 jours, 200 fichiers au plus.
  final CacheManager _manager = CacheManager(
    Config(
      'sawtiAudio',
      stalePeriod: const Duration(days: 60),
      maxNrOfCacheObjects: 200,
    ),
  );

  /// Le chemin du fichier sur l'appareil (téléchargé si besoin), ou
  /// l'adresse [url] elle-même sur le web ou en cas d'erreur.
  Future<String> localSource(String url) async {
    if (kIsWeb) return url;
    try {
      final file = await _manager.getSingleFile(url);
      return file.path;
    } catch (error) {
      debugPrint('Voix pas en cache, lecture en ligne : $error');
      return url;
    }
  }

  /// Télécharge à l'avance les voix [urls], pour qu'elles marchent hors
  /// ligne même si l'enfant ne les a jamais écoutées.
  Future<void> preload(Iterable<String> urls) async {
    if (kIsWeb) return;
    for (final url in urls) {
      try {
        await _manager.downloadFile(url);
      } catch (error) {
        debugPrint('Préchargement de la voix impossible : $error');
      }
    }
  }
}
