import 'dart:math';

import '../../data/models/progress.dart';
import 'game_type.dart';

/// Parties gardées pour savoir si un jeu est à retravailler.
const int recentGamesForRework = 5;

/// Étoiles gagnées dans chaque jeu (toutes les parties).
Map<String, int> starsByGame(List<Progress> progress) {
  final stars = <String, int>{};
  for (final p in progress) {
    if (!p.isGame) continue;
    stars[p.name] = (stars[p.name] ?? 0) + p.stars;
  }
  return stars;
}

/// Le jeu « Recommandé aujourd'hui », choisi parmi [games] :
/// - les moins joués (jamais joués d'abord) ;
/// - et ceux à retravailler : moins de 2 étoiles en moyenne sur les
///   [recentGamesForRework] dernières parties.
///
/// Le tirage dépend de la date : le même jeu reste proposé toute la
/// journée, un autre le lendemain.
GameType? recommendGame(
  List<GameType> games,
  List<Progress> progress,
  DateTime today,
) {
  if (games.isEmpty) return null;
  final played = <String, int>{};
  final recent = <String, List<int>>{};
  final sorted = progress.where((p) => p.isGame).toList()
    ..sort((a, b) => b.date.compareTo(a.date));
  for (final p in sorted) {
    played[p.name] = (played[p.name] ?? 0) + 1;
    final stars = recent.putIfAbsent(p.name, () => []);
    if (stars.length < recentGamesForRework) stars.add(p.stars);
  }

  final fewest = games.map((g) => played[g.id] ?? 0).reduce(min);
  final candidates = <GameType>{
    for (final game in games)
      if ((played[game.id] ?? 0) == fewest) game,
    for (final game in games)
      if (recent[game.id] case final stars? when stars.isNotEmpty)
        if (stars.reduce((a, b) => a + b) / stars.length < 2) game,
  }.toList();

  final seed = today.year * 10000 + today.month * 100 + today.day;
  return candidates[Random(seed).nextInt(candidates.length)];
}
