import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/child.dart';
import '../../data/repositories/child_repository.dart';
import '../settings/settings_provider.dart';
import 'game_rules.dart';
import 'game_type.dart';

/// Ce que les jeux retiennent pour chaque enfant, sur l'appareil (marche
/// sans Internet) : le niveau atteint dans chaque jeu et les mots ratés du
/// jeu image–mot.
///
/// Le niveau est aussi enregistré sur la fiche de l'enfant dans Firestore
/// (champ `niveauxJeux`) : il n'est pas perdu quand l'app est réinstallée,
/// ouverte dans un autre navigateur ou sur un autre téléphone.
class GameProgressStore {
  GameProgressStore(this._prefs, {this.child, this.repository});

  final SharedPreferences _prefs;

  /// L'enfant actif (avec ses niveaux enregistrés dans Firestore).
  final Child? child;
  final ChildRepository? repository;

  /// Nombre maximum de mots ratés gardés.
  static const int maxMissedWords = 20;

  /// Enfant utilisé quand aucun parent n'est connecté.
  static const String noChild = 'local';

  static String _levelKey(String childId, GameType game) =>
      'game_level_${childId}_${game.id}';

  static String _missedKey(String childId) => 'game_missed_$childId';

  /// Le plus haut niveau débloqué (1 à 3) : le meilleur entre celui gardé
  /// sur l'appareil et celui de la fiche de l'enfant.
  int level(String childId, GameType game) {
    final local = _prefs.getInt(_levelKey(childId, game)) ?? 1;
    final child = this.child;
    final remote = child != null && child.id == childId
        ? child.gameLevels[game.id] ?? 1
        : 1;
    return (local > remote ? local : remote).clamp(1, GameRules.maxLevel);
  }

  /// Enregistre la partie : débloque le niveau suivant si l'enfant a eu
  /// au moins 8/10 au plus haut niveau débloqué. Renvoie `true` si un
  /// nouveau niveau vient d'être débloqué.
  Future<bool> saveResult(
    String childId,
    GameType game, {
    required int playedLevel,
    required int score,
  }) async {
    final current = level(childId, game);
    if (playedLevel < current ||
        current >= GameRules.maxLevel ||
        !GameRules.unlocksNext(score)) {
      return false;
    }
    await _prefs.setInt(_levelKey(childId, game), current + 1);
    if (childId != noChild) {
      await repository?.saveGameLevel(childId, game.id, current + 1);
    }
    return true;
  }

  /// Les mots (ids de pictogrammes) ratés lors des dernières parties.
  List<String> missedWords(String childId) =>
      _prefs.getStringList(_missedKey(childId)) ?? const [];

  /// Met à jour la liste : les mots ratés y entrent (les plus récents en
  /// tête), les mots trouvés du premier coup en sortent.
  Future<void> saveWordResults(
    String childId, {
    required Set<String> missed,
    required Set<String> found,
  }) async {
    final list = [
      ...missed,
      for (final id in missedWords(childId))
        if (!missed.contains(id) && !found.contains(id)) id,
    ].take(maxMissedWords).toList();
    await _prefs.setStringList(_missedKey(childId), list);
  }
}

final gameProgressStoreProvider = Provider<GameProgressStore>((ref) {
  return GameProgressStore(
    ref.watch(sharedPreferencesProvider),
    child: ref.watch(selectedChildProvider),
    repository: ref.watch(childRepositoryProvider),
  );
});

/// L'id de l'enfant qui joue (ou [GameProgressStore.noChild]).
final playingChildIdProvider = Provider<String>((ref) {
  return ref.watch(selectedChildProvider.select((child) => child?.id)) ??
      GameProgressStore.noChild;
});
