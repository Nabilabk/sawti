/// Réglages et progrès de l'espace « Compter » d'un enfant. Rangé dans le
/// champ `compter` de la fiche de l'enfant, pour être le même sur tous les
/// téléphones (les deux parents, le thérapeute) :
///
/// ```
/// compter: {
///   objets: 'pomme',             // ou 'etoile', 'ballon', id de pictogramme
///   chiffres: 'occidentaux',     // ou 'orientaux' (١ ٢ ٣, en arabe)
///   series: {'4': 3, '7': 0},    // réussites de suite pour chaque nombre
/// }
/// ```
class CountingProfile {
  const CountingProfile({
    this.objects = defaultObjects,
    this.easternDigits = false,
    this.streaks = const {},
  });

  /// Les objets dessinés dans l'app. Toute autre valeur de [objects] est
  /// l'id d'un pictogramme de l'enfant (un jouet, un aliment...).
  static const List<String> drawnObjects = ['pomme', 'etoile', 'ballon'];
  static const String defaultObjects = 'pomme';

  /// Un nombre est maîtrisé quand il est trouvé du premier coup 3 fois de
  /// suite.
  static const int masteredStreak = 3;

  /// Ce que l'enfant compte dans les jeux.
  final String objects;

  /// Chiffres arabes orientaux (١ ٢ ٣) quand l'enfant est en arabe.
  final bool easternDigits;

  /// Nombre → réussites du premier coup de suite (0 : raté la dernière
  /// fois). Un nombre jamais demandé n'y est pas.
  final Map<int, int> streaks;

  bool get usesPictogram => !drawnObjects.contains(objects);

  /// Les nombres trouvés du premier coup 3 fois de suite.
  List<int> get mastered => _sorted((streak) => streak >= masteredStreak);

  /// Les nombres ratés la dernière fois qu'ils ont été demandés : ils
  /// reviennent plus souvent dans les jeux.
  List<int> get toRework => _sorted((streak) => streak == 0);

  /// Les nombres réussis, mais pas encore 3 fois de suite.
  List<int> get learning =>
      _sorted((streak) => streak > 0 && streak < masteredStreak);

  List<int> _sorted(bool Function(int streak) test) => [
    for (final MapEntry(:key, :value) in streaks.entries)
      if (test(value)) key,
  ]..sort();

  /// Les séries après une partie : un nombre raté au moins une fois repart
  /// de 0 ; sinon, chaque bonne réponse du premier coup l'augmente de 1.
  Map<int, int> streaksAfter({
    required List<int> found,
    required List<int> missed,
  }) {
    final result = {...streaks};
    final missedSet = missed.toSet();
    for (final number in missedSet) {
      result[number] = 0;
    }
    for (final number in found) {
      if (missedSet.contains(number)) continue;
      result[number] = (result[number] ?? 0) + 1;
    }
    return result;
  }

  CountingProfile copyWith({
    String? objects,
    bool? easternDigits,
    Map<int, int>? streaks,
  }) {
    return CountingProfile(
      objects: objects ?? this.objects,
      easternDigits: easternDigits ?? this.easternDigits,
      streaks: streaks ?? this.streaks,
    );
  }

  static Map<String, int> streaksToMap(Map<int, int> streaks) => {
    for (final MapEntry(:key, :value) in streaks.entries) '$key': value,
  };

  Map<String, dynamic> toMap() {
    return {
      'objets': objects,
      'chiffres': easternDigits ? 'orientaux' : 'occidentaux',
      'series': streaksToMap(streaks),
    };
  }

  factory CountingProfile.fromMap(Object? map) {
    if (map is! Map) return const CountingProfile();
    final objects = map['objets'];
    final series = map['series'];
    return CountingProfile(
      objects: objects is String && objects.isNotEmpty
          ? objects
          : defaultObjects,
      easternDigits: map['chiffres'] == 'orientaux',
      streaks: {
        if (series is Map)
          for (final MapEntry(:key, :value) in series.entries)
            if (int.tryParse('$key') case final int number when value is num)
              number: value.toInt(),
      },
    );
  }
}
