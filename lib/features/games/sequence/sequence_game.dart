import 'dart:math';

import '../../../data/models/pictogram.dart';
import '../../../data/models/routine.dart';
import '../../../data/seed/sequences.dart';
import '../game_rules.dart';

/// Séquences à remettre dans l'ordre par partie.
const int sequencesPerGame = 3;

/// Il faut au moins 3 étapes différentes pour jouer avec une routine.
const int sequenceMinSteps = 3;

/// Images à ranger : niveau 1 = 3, niveau 2 = 4, niveau 3 = 5.
int sequenceStepsForLevel(int level) => level.clamp(1, GameRules.maxLevel) + 2;

/// Une routine de l'enfant utilisée comme séquence : ses étapes dont le
/// pictogramme existe encore, sans image en double (deux images pareilles
/// n'auraient pas d'ordre).
class RoutineSequence {
  const RoutineSequence({
    required this.id,
    required this.name,
    required this.steps,
  });

  final String id;
  final String name;
  final List<Pictogram> steps;

  /// La séquence de [routine], ou `null` s'il reste moins de
  /// [sequenceMinSteps] étapes.
  static RoutineSequence? from(Routine routine, List<Pictogram> pictograms) {
    final byId = {for (final p in pictograms) p.id: p};
    final seen = <String>{};
    final steps = <Pictogram>[
      for (final step in routine.steps)
        if (byId[step.pictogramId] case final pictogram?)
          if (seen.add(pictogram.image)) pictogram,
    ];
    if (steps.length < sequenceMinSteps) return null;
    return RoutineSequence(id: routine.id, name: routine.name, steps: steps);
  }
}

/// Une séquence à remettre dans l'ordre.
class SequenceRound {
  const SequenceRound({
    required this.nameFr,
    required this.nameAr,
    required this.steps,
    required this.tray,
    this.isRoutine = false,
    this.words,
    this.roles,
    this.sentence,
    this.fixed = 0,
  });

  final String nameFr;
  final String nameAr;

  /// Une routine de l'enfant (la consigne change).
  final bool isRoutine;

  /// Les étapes dans le bon ordre.
  final List<Pictogram> steps;

  /// L'ordre mélangé de départ : index dans [steps].
  final List<int> tray;

  /// « Range les mots » : le mot écrit sous chaque image, son rôle (sujet,
  /// verbe…) qui colore la case, et la phrase entière lue à la fin.
  final List<String>? words;
  final List<String>? roles;
  final String? sentence;

  /// Étapes déjà en place au début (le premier mot, au niveau 1).
  final int fixed;

  String name(String language) => language == 'ar' ? nameAr : nameFr;
}

/// Les index de 0 à [count] - 1 mélangés, jamais déjà dans l'ordre.
List<int> shuffledOrder(int count, Random random) {
  final order = [for (var i = 0; i < count; i++) i];
  if (count < 2) return order;
  do {
    order.shuffle(random);
  } while (_isSorted(order));
  return order;
}

bool _isSorted(List<int> order) {
  for (var i = 1; i < order.length; i++) {
    if (order[i] < order[i - 1]) return false;
  }
  return true;
}

/// Les séquences d'une partie : des activités de tous les jours, ou
/// [routine] si l'enfant a choisi une de ses routines.
List<SequenceRound> buildSequenceRounds({
  required int level,
  required Random random,
  RoutineSequence? routine,
}) {
  final count = sequenceStepsForLevel(level);
  if (routine != null) {
    return [
      for (var i = 0; i < sequencesPerGame; i++)
        _routineRound(routine, count, random),
    ];
  }
  final seeds = [...sequenceSeeds]..shuffle(random);
  return [
    for (final seed in seeds.take(sequencesPerGame))
      SequenceRound(
        nameFr: seed.labelFr,
        nameAr: seed.labelAr,
        steps: seed.pick(count),
        tray: shuffledOrder(count, random),
      ),
  ];
}

/// [count] étapes de la routine (ou toutes, si elle est plus courte),
/// tirées au hasard mais gardées dans l'ordre.
SequenceRound _routineRound(RoutineSequence routine, int count, Random random) {
  final indexes = [for (var i = 0; i < routine.steps.length; i++) i]
    ..shuffle(random);
  final kept = indexes.take(count).toList()..sort();
  return SequenceRound(
    nameFr: routine.name,
    nameAr: routine.name,
    isRoutine: true,
    steps: [for (final i in kept) routine.steps[i]],
    tray: shuffledOrder(kept.length, random),
  );
}

/// Placements comptés dans le score : la dernière image n'a plus qu'une
/// case possible, elle ne compte pas.
int sequenceTotal(List<SequenceRound> rounds) => rounds.fold(
  0,
  (total, round) => total + round.steps.length - 1 - round.fixed,
);
