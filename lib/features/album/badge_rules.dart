import 'dart:math' as math;

import '../../core/time_of_day.dart';
import '../../data/models/badge.dart';
import '../../data/models/counting_profile.dart';
import '../../data/models/letters_profile.dart';
import '../../data/models/progress.dart';
import '../../data/seed/badges.dart';
import '../../data/seed/letters.dart';

/// Quand l'enfant a maîtrisé chaque nombre pour la première fois : les
/// parties de « Compter » sont rejouées dans l'ordre ([ordered] : de la
/// plus ancienne à la plus récente).
Map<int, DateTime> numbersMastered(List<Progress> ordered) {
  final result = <int, DateTime>{};
  var profile = const CountingProfile();
  for (final game in ordered) {
    if (!game.isCounting) continue;
    profile = profile.copyWith(
      streaks: profile.streaksAfter(
        found: [for (final n in game.found) ?int.tryParse(n)],
        missed: [for (final n in game.missed) ?int.tryParse(n)],
      ),
    );
    for (final number in profile.mastered) {
      result.putIfAbsent(number, () => game.date);
    }
  }
  return result;
}

/// Pareil pour les lettres de « Lettres ».
Map<String, DateTime> lettersMastered(List<Progress> ordered) {
  final result = <String, DateTime>{};
  var profile = const LettersProfile();
  for (final game in ordered) {
    if (!game.isLetters) continue;
    profile = LettersProfile(
      streaks: profile.streaksAfter(found: game.found, missed: game.missed),
    );
    for (final letter in profile.mastered) {
      result.putIfAbsent(letter, () => game.date);
    }
  }
  return result;
}

/// Où en est l'enfant pour les 15 badges, calculé à partir de toutes ses
/// activités [progress] (dans n'importe quel ordre).
///
/// [numbers] et [letters] : ceux maîtrisés sur sa fiche. Ils comptent même
/// si les parties correspondantes ne sont plus là (profil importé) ; leur
/// date est alors [now].
List<BadgeProgress> computeBadges({
  required List<Progress> progress,
  required DateTime now,
  List<int> numbers = const [],
  List<String> letters = const [],
}) {
  final ordered = [...progress]..sort((a, b) => a.date.compareTo(b.date));
  final numberDates = {for (final n in numbers) n: now}
    ..addAll(numbersMastered(ordered));
  final letterDates = {for (final l in letters) l: now}
    ..addAll(lettersMastered(ordered));

  List<DateTime> dates(bool Function(Progress) test) => [
    for (final p in ordered)
      if (test(p)) p.date,
  ];

  /// Une date par étape, de la plus ancienne à la plus récente : le badge
  /// est gagné à la [target]-ième.
  BadgeProgress reach(BadgeSeed badge, List<DateTime> steps, {int? target}) {
    final needed = target ?? badge.target;
    final sorted = [...steps]..sort();
    return BadgeProgress(
      badge: badge,
      count: math.min(sorted.length, needed),
      target: needed,
      earnedAt: sorted.length >= needed ? sorted[needed - 1] : null,
    );
  }

  List<DateTime> upTo(int last) => [
    for (final MapEntry(:key, :value) in numberDates.entries)
      if (key >= 1 && key <= last) value,
  ];

  /// L'alphabet le plus avancé, français ou arabe.
  BadgeProgress alphabet(BadgeSeed badge) {
    final options = [
      for (final seeds in [frenchLetters, arabicLetters])
        reach(badge, [
          for (final seed in seeds) ?letterDates[seed.letter],
        ], target: seeds.length),
    ];
    return options.reduce(
      (a, b) => b.count * a.target > a.count * b.target ? b : a,
    );
  }

  /// Les étoiles s'ajoutent : le jour où le total est atteint.
  BadgeProgress stars(BadgeSeed badge) {
    var total = 0;
    DateTime? earnedAt;
    for (final p in ordered) {
      total += p.stars;
      if (total >= badge.target) {
        earnedAt = p.date;
        break;
      }
    }
    return BadgeProgress(
      badge: badge,
      count: math.min(total, badge.target),
      target: badge.target,
      earnedAt: earnedAt,
    );
  }

  return [
    for (final badge in badges)
      switch (badge.id) {
        'phrase1' || 'phrases50' => reach(badge, dates((p) => p.isSentence)),
        'phrase5' => reach(
          badge,
          // Pour une phrase, le score est son nombre d'images.
          dates((p) => p.isSentence && p.score >= 5),
        ),
        'matin7' => reach(
          badge,
          dates((p) => p.isRoutine && momentOfDay(p.date) == 'matin'),
        ),
        'routines20' => reach(badge, dates((p) => p.isRoutine)),
        'compter10' => reach(badge, upTo(10)),
        'compter20' => reach(badge, upTo(20)),
        'lettres10' => reach(badge, letterDates.values.toList()),
        'lettres_toutes' => alphabet(badge),
        'dessin1' || 'dessins10' => reach(badge, dates((p) => p.isDrawing)),
        'histoires5' => reach(badge, dates((p) => p.isStory)),
        'emotions5' => reach(
          badge,
          dates((p) => p.isGame && p.name == 'emotions'),
        ),
        'jeux30' => reach(badge, dates((p) => p.isGame)),
        'etoiles100' => stars(badge),
        _ => BadgeProgress(badge: badge, count: 0, target: badge.target),
      },
  ];
}
