import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/badge.dart';
import 'package:autism_app/data/models/goal.dart';
import 'package:autism_app/data/models/mood.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/visual_message.dart';
import 'package:autism_app/data/models/week_summary.dart';

Progress _p(String type, DateTime date, {int stars = 1}) => Progress(
  id: '$type$date',
  type: type,
  name: type,
  score: 0,
  stars: stars,
  date: date,
);

Mood _mood(String date, String mood) =>
    Mood(date: date, mood: mood, time: DateTime(2026));

VisualMessage _message(DateTime date, {String reply = ''}) => VisualMessage(
  id: '$date',
  pictos: const [],
  textFr: '',
  textAr: '',
  authorId: 'p',
  authorName: '',
  role: 'parent',
  sentAt: date,
  replyId: reply,
);

WeekSummary _extras({
  List<VisualMessage> messages = const [],
  int messageLimit = 60,
  List<ChildBadge> badges = const [],
  int cards = 0,
}) => WeekSummary.compute(
  week: DateTime(2026, 11, 23),
  progress: const [],
  moods: const [],
  goals: const [],
  previousGoals: const [],
  mastered: 0,
  messages: messages,
  messageLimit: messageLimit,
  badges: badges,
  cards: cards,
  previousCards: 2,
);

void main() {
  test('la semaine résumée est la dernière semaine terminée', () {
    // Lundi 30 novembre 2026 → semaine du lundi 23.
    expect(
      WeekSummary.summarizedWeek(DateTime(2026, 11, 30, 8)),
      DateTime(2026, 11, 23),
    );
    expect(
      WeekSummary.summarizedWeek(DateTime(2026, 12, 6, 20)),
      DateTime(2026, 11, 23),
    );
  });

  test("compte chaque indicateur et le compare à la semaine d'avant", () {
    final summary = WeekSummary.compute(
      week: DateTime(2026, 11, 23),
      progress: [
        for (var i = 0; i < 4; i++)
          _p(progressTypeRoutine, DateTime(2026, 11, 24, 8 + i)),
        _p(progressTypeRoutine, DateTime(2026, 11, 17, 8)),
        _p(progressTypeSentence, DateTime(2026, 11, 29, 23, 59)),
        _p(progressTypeGame, DateTime(2026, 11, 18), stars: 3),
        // Semaine en cours : pas comptée.
        _p(progressTypeRoutine, DateTime(2026, 11, 30, 8)),
      ],
      moods: [
        _mood('2026-11-23', moodTriste),
        _mood('2026-11-24', moodContent),
        _mood('2026-11-25', moodContent),
        _mood('2026-11-30', moodColere),
      ],
      goals: const [
        Goal(id: 'a', type: goalTypeRoutine, target: '', count: 2, done: 4),
        Goal(id: 'b', type: goalTypeGame, target: '', count: 2, done: 0),
      ],
      previousGoals: const [],
      mastered: 5,
    );
    expect(summary.routines.value, 4);
    expect(summary.routines.delta, 3);
    expect(summary.sentences.value, 1);
    expect(summary.games.value, 0);
    expect(summary.games.delta, -1);
    expect(summary.stars.value, 5);
    expect(summary.stars.previous, 4);
    expect(summary.goalsReached.value, 1);
    expect(summary.goalsTotal, 2);
    expect(summary.mastered.comparable, isFalse);
    expect(summary.topMood, moodContent);
  });

  test('messages, badges et cartes imprimées de la semaine', () {
    final summary = _extras(
      messages: [
        // Semaine en cours : pas comptée.
        _message(DateTime(2026, 11, 30)),
        _message(DateTime(2026, 11, 29, 23, 59), reply: 'oui'),
        _message(DateTime(2026, 11, 23)),
        _message(DateTime(2026, 11, 22, 23, 59), reply: 'non'),
      ],
      badges: [
        ChildBadge(id: 'phrases50', earnedAt: DateTime(2026, 11, 27)),
        ChildBadge(id: 'phrase1', earnedAt: DateTime(2026, 11, 24)),
        ChildBadge(id: 'matin7', earnedAt: DateTime(2026, 11, 30)),
      ],
      cards: 16,
    );
    expect(summary.messages.value, 2);
    expect(summary.messages.previous, 1);
    expect(summary.messageCount.replied, 1);
    expect(summary.messageCount.label, '2');
    expect(summary.badgeIds, ['phrase1', 'phrases50']);
    expect(summary.badges.delta, 2);
    expect(summary.cards.delta, 14);
    expect(summary.isEmpty, isFalse);
    expect(_extras().isEmpty, isTrue);
  });

  test("une liste de messages coupée ne donne jamais un faux compte", () {
    final summary = _extras(
      messageLimit: 2,
      messages: [
        _message(DateTime(2026, 11, 26)),
        _message(DateTime(2026, 11, 25)),
      ],
    );
    expect(summary.messageCount.label, '2+');
    expect(summary.messages.comparable, isFalse);
  });

  test("la semaine d'avant commence toujours un lundi à minuit", () {
    var week = DateTime(2026, 12, 28);
    for (var i = 0; i < 60; i++) {
      week = WeekSummary.previousWeek(week);
      expect(week.weekday, DateTime.monday);
      expect(week.hour, 0);
    }
  });

  test("humeurs à égalité : la plus récente l'emporte", () {
    expect(
      WeekSummary.mostFrequentMood([
        _mood('2026-11-23', moodTriste),
        _mood('2026-11-26', moodContent),
      ], DateTime(2026, 11, 23)),
      moodContent,
    );
    expect(WeekSummary.mostFrequentMood([], DateTime(2026, 11, 23)), isNull);
  });
}
