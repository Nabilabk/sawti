import 'progress.dart';

/// Parties jouées à un niveau d'un jeu et total des scores (sur 10).
class LevelStats {
  const LevelStats({this.played = 0, this.scoreSum = 0});

  final int played;
  final int scoreSum;

  /// Taux de réussite moyen, de 0 à 1 (score moyen sur 10).
  double get rate => played == 0 ? 0 : scoreSum / (played * 10);

  LevelStats operator +(LevelStats other) => LevelStats(
    played: played + other.played,
    scoreSum: scoreSum + other.scoreSum,
  );
}

/// Pour une émotion du jeu : trouvée du premier coup ou ratée.
class EmotionStats {
  const EmotionStats({this.found = 0, this.missed = 0});

  final int found;
  final int missed;

  int get total => found + missed;
  double get rate => total == 0 ? 0 : found / total;

  EmotionStats operator +(EmotionStats other) =>
      EmotionStats(found: found + other.found, missed: missed + other.missed);
}

/// Les chiffres d'une semaine (du lundi au dimanche) pour les graphiques.
///
/// C'est aussi le document agrégé `children/{id}/stats/{semaine}`, mis à
/// jour à chaque `record()` : les graphiques lisent quelques documents au
/// lieu de toutes les activités.
///
/// Forme du document :
/// ```
/// jours:    { "0": { etoiles, routines, parties, histoires }, ... "6" }
/// niveaux:  { "emotions": { "1": { parties, score } } }
/// emotions: { "content": { trouves, rates } }
/// cartes:   cartes imprimées par le parent
/// ```
class WeekStats {
  WeekStats({
    required this.week,
    List<int>? starsPerDay,
    List<int>? routinesPerDay,
    List<int>? gamesPerDay,
    List<int>? storiesPerDay,
    this.levels = const {},
    this.emotions = const {},
    this.printedCards = 0,
  }) : starsPerDay = starsPerDay ?? List.filled(7, 0),
       routinesPerDay = routinesPerDay ?? List.filled(7, 0),
       gamesPerDay = gamesPerDay ?? List.filled(7, 0),
       storiesPerDay = storiesPerDay ?? List.filled(7, 0);

  /// Le lundi à minuit.
  final DateTime week;
  final List<int> starsPerDay;
  final List<int> routinesPerDay;
  final List<int> gamesPerDay;
  final List<int> storiesPerDay;

  /// Jeu → niveau (1 à 3) → parties et scores.
  final Map<String, Map<int, LevelStats>> levels;

  /// Émotion → trouvée / ratée (jeu des émotions).
  final Map<String, EmotionStats> emotions;

  /// Cartes imprimées par le parent (« Imprimer mes pictogrammes »).
  final int printedCards;

  int get stars => _sum(starsPerDay);
  int get routines => _sum(routinesPerDay);
  int get games => _sum(gamesPerDay);
  int get stories => _sum(storiesPerDay);

  bool get isEmpty => stars == 0 && routines == 0 && games == 0 && stories == 0;

  static int _sum(List<int> list) => list.fold(0, (a, b) => a + b);

  /// Les champs à augmenter dans le document de la semaine pour
  /// l'activité [progress] (chemins avec des points, par exemple
  /// `jours.2.etoiles`). Vide si l'activité n'est pas dans la semaine
  /// [week].
  static Map<String, int> increments(Progress progress, DateTime week) {
    final day = DateTime(
      progress.date.year,
      progress.date.month,
      progress.date.day,
    ).difference(week).inDays;
    if (day < 0 || day > 6) return const {};
    final result = <String, int>{};
    void add(String path, int value) {
      if (value != 0) result[path] = (result[path] ?? 0) + value;
    }

    add('jours.$day.etoiles', progress.stars);
    if (progress.isRoutine) add('jours.$day.routines', 1);
    if (progress.isStory) add('jours.$day.histoires', 1);
    if (progress.isSentence) add('jours.$day.phrases', 1);
    if (progress.isGame) {
      add('jours.$day.parties', 1);
      if (progress.level > 0) {
        final base = 'niveaux.${progress.name}.${progress.level}';
        add('$base.parties', 1);
        // Un score de 0 compte quand même la partie (déjà ajoutée).
        add('$base.score', progress.score);
      }
      // Seul le jeu des émotions garde des émotions (« Compter » et
      // « Lettres » gardent des nombres et des lettres).
      if (progress.type == progressTypeGame && progress.name == 'emotions') {
        for (final emotion in progress.found) {
          add('emotions.$emotion.trouves', 1);
        }
        for (final emotion in progress.missed) {
          add('emotions.$emotion.rates', 1);
        }
      }
    }
    return result;
  }

  /// Calcule la semaine qui commence le lundi [week] à partir des
  /// activités [all] (même résultat que le document agrégé).
  factory WeekStats.fromProgress(List<Progress> all, DateTime week) {
    final map = <String, dynamic>{};
    for (final progress in all) {
      for (final MapEntry(:key, :value) in increments(progress, week).entries) {
        final parts = key.split('.');
        var node = map;
        for (final part in parts.take(parts.length - 1)) {
          node = node.putIfAbsent(
            part,
            () => <String, dynamic>{},
          ) as Map<String, dynamic>;
        }
        node[parts.last] = ((node[parts.last] as int?) ?? 0) + value;
      }
    }
    return WeekStats.fromMap(week, map);
  }

  factory WeekStats.fromMap(DateTime week, Map<String, dynamic> map) {
    List<int> perDay(String field) => [
      for (var day = 0; day < 7; day++)
        _int(_child(map['jours'], '$day')?[field]),
    ];
    final levels = <String, Map<int, LevelStats>>{};
    final rawLevels = map['niveaux'];
    if (rawLevels is Map) {
      for (final MapEntry(key: game, value: byLevel) in rawLevels.entries) {
        if (byLevel is! Map) continue;
        levels['$game'] = {
          for (final MapEntry(key: level, value: data) in byLevel.entries)
            if (int.tryParse('$level') case final int number when data is Map)
              number: LevelStats(
                played: _int(data['parties']),
                scoreSum: _int(data['score']),
              ),
        };
      }
    }
    final rawEmotions = map['emotions'];
    return WeekStats(
      week: week,
      starsPerDay: perDay('etoiles'),
      routinesPerDay: perDay('routines'),
      gamesPerDay: perDay('parties'),
      storiesPerDay: perDay('histoires'),
      levels: levels,
      emotions: {
        if (rawEmotions is Map)
          for (final MapEntry(:key, :value) in rawEmotions.entries)
            if (value is Map)
              '$key': EmotionStats(
                found: _int(value['trouves']),
                missed: _int(value['rates']),
              ),
      },
      printedCards: _int(map['cartes']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'jours': {
        for (var day = 0; day < 7; day++)
          '$day': {
            'etoiles': starsPerDay[day],
            'routines': routinesPerDay[day],
            'parties': gamesPerDay[day],
            'histoires': storiesPerDay[day],
          },
      },
      'niveaux': {
        for (final MapEntry(key: game, value: byLevel) in levels.entries)
          game: {
            for (final MapEntry(key: level, value: stats) in byLevel.entries)
              '$level': {'parties': stats.played, 'score': stats.scoreSum},
          },
      },
      'emotions': {
        for (final MapEntry(:key, :value) in emotions.entries)
          key: {'trouves': value.found, 'rates': value.missed},
      },
      if (printedCards > 0) 'cartes': printedCards,
    };
  }

  static Map<dynamic, dynamic>? _child(Object? map, String key) {
    if (map is! Map) return null;
    final value = map[key];
    return value is Map ? value : null;
  }

  static int _int(Object? value) => value is num ? value.toInt() : 0;
}

/// Les chiffres cumulés de plusieurs semaines (niveaux et émotions).
class PeriodTotals {
  PeriodTotals(Iterable<WeekStats> weeks) {
    for (final week in weeks) {
      for (final MapEntry(key: game, value: byLevel) in week.levels.entries) {
        final target = levels.putIfAbsent(game, () => {});
        for (final MapEntry(key: level, value: stats) in byLevel.entries) {
          target[level] = (target[level] ?? const LevelStats()) + stats;
        }
      }
      for (final MapEntry(:key, :value) in week.emotions.entries) {
        emotions[key] = (emotions[key] ?? const EmotionStats()) + value;
      }
    }
  }

  final Map<String, Map<int, LevelStats>> levels = {};
  final Map<String, EmotionStats> emotions = {};

  /// Les émotions vues, de la mieux reconnue à la moins bien reconnue.
  List<MapEntry<String, EmotionStats>> get emotionsByRate {
    final list = emotions.entries.where((e) => e.value.total > 0).toList()
      ..sort((a, b) {
        final byRate = b.value.rate.compareTo(a.value.rate);
        return byRate != 0 ? byRate : b.value.total.compareTo(a.value.total);
      });
    return list;
  }
}

/// La période des statistiques avancées.
enum StatsPeriod {
  week(1),
  month(4),
  quarter(13);

  const StatsPeriod(this.weeks);

  /// Nombre de semaines affichées.
  final int weeks;

  /// Les lundis de la période, du plus ancien au plus récent, la dernière
  /// semaine étant celle qui commence le lundi [current].
  List<DateTime> mondays(DateTime current) => [
    for (var i = weeks - 1; i >= 0; i--)
      DateTime(current.year, current.month, current.day - 7 * i),
  ];
}
