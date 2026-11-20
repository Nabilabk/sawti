import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/goal.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/repositories/goals_repository.dart';

Progress _activity(String type, String name) => Progress(
  id: 'p',
  type: type,
  name: name,
  score: 0,
  stars: 1,
  date: DateTime(2026, 11, 18, 9),
);

void main() {
  test('toMap / fromMap avec les noms du plan (type, cible, nombre, fait)', () {
    const goal = Goal(
      id: 'g1',
      type: goalTypeGame,
      target: 'emotions',
      count: 5,
      done: 2,
      authorId: 't1',
    );
    final map = goal.toMap();
    expect(map['cible'], 'emotions');
    expect(map['nombre'], 5);
    expect(map['fait'], 2);
    final back = Goal.fromMap(map);
    expect(back.target, 'emotions');
    expect(back.count, 5);
    expect(back.done, 2);
    expect(back.authorId, 't1');
  });

  test('Une cible vide accepte toutes les activités du même type', () {
    const any = Goal(id: 'a', type: goalTypeRoutine, target: '', count: 3);
    const matin = Goal(id: 'm', type: goalTypeRoutine, target: 'Matin', count: 3);
    expect(any.matches(_activity(progressTypeRoutine, 'Soir')), isTrue);
    expect(matin.matches(_activity(progressTypeRoutine, 'Soir')), isFalse);
    expect(matin.matches(_activity(progressTypeRoutine, 'Matin')), isTrue);
    expect(any.matches(_activity(progressTypeGame, 'Matin')), isFalse);
  });

  test('fait augmente et le bonus est donné une seule fois', () {
    var goals = const [
      Goal(id: 'g', type: goalTypeGame, target: 'tri', count: 2),
      Goal(id: 'h', type: goalTypeStory, target: '', count: 1),
    ];
    final game = _activity(progressTypeGame, 'tri');

    var update = applyProgressToGoals(goals, game);
    expect(update.changed, isTrue);
    expect(update.reached, isEmpty);
    expect(update.goals.first.done, 1);

    update = applyProgressToGoals(update.goals, game);
    expect(update.reached.single.id, 'g');
    expect(update.goals.first.reached, isTrue);

    // Déjà atteint : plus rien ne bouge, pas de deuxième bonus.
    goals = update.goals;
    update = applyProgressToGoals(goals, game);
    expect(update.changed, isFalse);
    expect(update.reached, isEmpty);
    expect(update.goals.first.done, 2);
  });

  test('Le document de la semaine porte le nom du lundi', () {
    expect(GoalsRepository.weekKey(DateTime(2026, 11, 20, 15)), '2026-11-16');
    expect(GoalsRepository.weekKey(DateTime(2026, 11, 22, 23)), '2026-11-16');
  });
}
