import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/repositories/progress_repository.dart';

Progress _activity(
  DateTime date, {
  String type = progressTypeGame,
  String name = 'emotions',
  int score = 0,
  int stars = 1,
  int seconds = 0,
}) {
  return Progress(
    id: '$date',
    type: type,
    name: name,
    score: score,
    stars: stars,
    date: date,
    durationSeconds: seconds,
  );
}

void main() {
  test('La semaine commence le lundi à minuit', () {
    // Le mardi 10 novembre 2026 → lundi 9.
    expect(weekStart(DateTime(2026, 11, 10, 15, 30)), DateTime(2026, 11, 9));
    // Le dimanche 15 → encore le lundi 9.
    expect(weekStart(DateTime(2026, 11, 15, 23)), DateTime(2026, 11, 9));
    // Le lundi lui-même.
    expect(weekStart(DateTime(2026, 11, 9, 0, 1)), DateTime(2026, 11, 9));
  });

  group('ProgressStats.forWeek', () {
    final monday = DateTime(2026, 11, 9);
    final all = [
      _activity(DateTime(2026, 11, 9, 8), name: 'emotions', score: 6),
      _activity(
        DateTime(2026, 11, 9, 18),
        name: 'emotions',
        score: 9,
        stars: 3,
      ),
      _activity(DateTime(2026, 11, 11, 10), name: 'memoire', score: 7),
      _activity(
        DateTime(2026, 11, 12, 7),
        type: progressTypeRoutine,
        name: 'Matin',
        stars: 2,
        seconds: 600,
      ),
      _activity(
        DateTime(2026, 11, 15, 7),
        type: progressTypeRoutine,
        name: 'Matin',
        stars: 2,
        seconds: 300,
      ),
      // Semaine précédente et semaine suivante : ignorées.
      _activity(DateTime(2026, 11, 8, 20), stars: 3),
      _activity(DateTime(2026, 11, 16, 0), stars: 3),
    ];
    final stats = ProgressStats.forWeek(all, monday);

    test('étoiles par jour, du lundi au dimanche', () {
      expect(stats.starsPerDay, [4, 0, 1, 2, 0, 0, 2]);
      expect(stats.weekStars, 9);
    });

    test('routines terminées et jeux joués', () {
      expect(stats.routinesDone, 2);
      expect(stats.gamesPlayed, 3);
    });

    test('meilleur score par jeu', () {
      expect(stats.bestScoreByGame, {'emotions': 9, 'memoire': 7});
    });

    test('temps moyen par routine', () {
      expect(stats.averageRoutineDuration, const Duration(seconds: 450));
    });

    test('sans routine chronométrée, pas de temps moyen', () {
      final empty = ProgressStats.forWeek(const [], monday);
      expect(empty.averageRoutineDuration, isNull);
      expect(empty.starsPerDay, List.filled(7, 0));
    });
  });

  test('Total des étoiles et 10 dernières activités', () {
    final list = [
      for (var i = 0; i < 15; i++)
        _activity(DateTime(2026, 11, 1 + i), stars: 2),
    ];
    expect(ProgressStats.sumStars(list), 30);
    final latest = ProgressStats.latest(list);
    expect(latest, hasLength(10));
    expect(latest.first.date, DateTime(2026, 11, 15));
  });

  test('Progress : aller-retour avec les champs Firestore du plan', () {
    final progress = _activity(
      DateTime(2026, 11, 11, 9),
      score: 8,
      stars: 3,
      seconds: 120,
    );
    final map = progress.toMap();
    expect(map.keys, containsAll(['type', 'nom', 'score', 'etoiles', 'date']));
    expect(map['date'], isA<Timestamp>());
    final back = Progress.fromMap('id', map);
    expect(back.score, 8);
    expect(back.stars, 3);
    expect(back.durationSeconds, 120);
    expect(back.date, DateTime(2026, 11, 11, 9));
  });

  test('Child : photo et thérapeutes, anciens documents sans ces champs', () {
    final old = Child.fromMap('c', {
      'firstName': 'Lina',
      'age': 6,
      'language': 'fr',
    });
    expect(old.photo, '');
    expect(old.therapists, isEmpty);

    final child = old.copyWith(photo: 'data:x', therapists: ['t1']);
    expect(child.toMap()['therapeutes'], ['t1']);
    expect(Child.fromMap('c', child.toMap()).photo, 'data:x');
  });
}
