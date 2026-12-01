import '../seed/letters.dart';
import 'counting_profile.dart';

/// Progrès de l'espace « Lettres » d'un enfant. Rangé dans le champ
/// `lettres` de la fiche de l'enfant, comme « Compter » :
///
/// ```
/// lettres: { series: {'A': 3, 'ب': 0} }   // réussites de suite
/// ```
class LettersProfile {
  const LettersProfile({this.streaks = const {}});

  /// Une lettre est maîtrisée quand elle est trouvée du premier coup 3 fois
  /// de suite (comme les nombres).
  static const int masteredStreak = CountingProfile.masteredStreak;

  /// Lettre → réussites du premier coup de suite (0 : ratée la dernière
  /// fois). Une lettre jamais demandée n'y est pas.
  final Map<String, int> streaks;

  List<String> get mastered => _ordered((streak) => streak >= masteredStreak);

  /// Les lettres ratées la dernière fois : elles reviennent plus souvent
  /// dans les jeux.
  List<String> get toRework => _ordered((streak) => streak == 0);

  /// Les lettres réussies, mais pas encore 3 fois de suite.
  List<String> get learning =>
      _ordered((streak) => streak > 0 && streak < masteredStreak);

  /// Dans l'ordre de l'alphabet (français puis arabe).
  List<String> _ordered(bool Function(int streak) test) => [
    for (final seed in [...frenchLetters, ...arabicLetters])
      if (streaks[seed.letter] case final streak? when test(streak))
        seed.letter,
  ];

  /// Les séries après une partie : une lettre ratée au moins une fois
  /// repart de 0 ; sinon, chaque bonne réponse du premier coup l'augmente.
  Map<String, int> streaksAfter({
    required List<String> found,
    required List<String> missed,
  }) {
    final result = {...streaks, for (final letter in missed) letter: 0};
    for (final letter in found) {
      if (missed.contains(letter)) continue;
      result[letter] = (result[letter] ?? 0) + 1;
    }
    return result;
  }

  Map<String, dynamic> toMap() => {'series': streaks};

  factory LettersProfile.fromMap(Object? map) {
    final series = map is Map ? map['series'] : null;
    return LettersProfile(
      streaks: {
        if (series is Map)
          for (final MapEntry(:key, :value) in series.entries)
            if (key is String && value is num) key: value.toInt(),
      },
    );
  }
}
