import 'dart:math';

/// Règles communes aux 4 jeux.
class GameRules {
  GameRules._();

  /// Questions (ou objets à ranger) par partie.
  static const int questionsPerGame = 10;

  static const int maxLevel = 3;

  /// Bonnes réponses (sur 10) pour débloquer le niveau suivant.
  static const int unlockScore = 8;

  /// Nombre de choix : niveau 1 = 2, niveau 2 = 3, niveau 3 = 4.
  static int choicesForLevel(int level) => level.clamp(1, maxLevel) + 1;

  /// Étoiles gagnées (1 à 3) pour [score] bonnes réponses sur [total].
  /// Toujours au moins une étoile : l'enfant a joué jusqu'au bout.
  static int starsForScore(int score, {int total = questionsPerGame}) {
    if (total <= 0) return 1;
    final ratio = score / total;
    if (ratio >= 0.9) return 3;
    if (ratio >= 0.6) return 2;
    return 1;
  }

  /// Le niveau suivant est-il débloqué par cette partie ?
  static bool unlocksNext(int score) => score >= unlockScore;
}

/// Tire [count] éléments de [items] au hasard, sans jamais donner deux fois
/// de suite le même (sauf s'il n'y a qu'un seul élément). Un élément qui
/// apparaît plusieurs fois dans [items] a plus de chances d'être tiré.
List<T> drawWithoutRepeat<T>(List<T> items, int count, Random random) {
  if (items.isEmpty) return const [];
  final distinct = items.toSet();
  final result = <T>[];
  var bag = <T>[];
  while (result.length < count) {
    if (bag.isEmpty) bag = [...items]..shuffle(random);
    final previous = result.isEmpty ? null : result.last;
    var index = bag.indexWhere((item) => item != previous);
    if (index == -1) {
      if (distinct.length == 1) {
        index = 0;
      } else {
        // Le sac ne contient plus que l'élément précédent : on le remplit.
        bag.addAll([...items]..shuffle(random));
        continue;
      }
    }
    result.add(bag.removeAt(index));
  }
  return result;
}
