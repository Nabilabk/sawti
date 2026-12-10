import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/badge.dart';
import 'package:autism_app/data/models/drawing.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/seed/badges.dart';
import 'package:autism_app/features/album/album_entries.dart';
import 'package:autism_app/features/album/badge_rules.dart';

final _now = DateTime(2026, 12, 12, 10);

Progress _p(
  String type, {
  int day = 1,
  int hour = 15,
  String name = 'x',
  int stars = 0,
  int score = 0,
  List<String> found = const [],
  List<String> missed = const [],
}) => Progress(
  id: '$type$day$hour$name',
  type: type,
  name: name,
  score: score,
  stars: stars,
  date: DateTime(2026, 12, day, hour),
  found: found,
  missed: missed,
);

BadgeProgress _badge(
  String id,
  List<Progress> progress, {
  List<int> numbers = const [],
}) => computeBadges(
  progress: progress,
  now: _now,
  numbers: numbers,
).firstWhere((p) => p.badge.id == id);

void main() {
  test('15 badges, tous différents, avec leurs textes', () {
    expect(badges, hasLength(15));
    expect({for (final b in badges) b.id}, hasLength(15));
    for (final badge in badges) {
      for (final text in [
        badge.nameFr,
        badge.nameAr,
        badge.hintFr,
        badge.hintAr,
      ]) {
        expect(text, isNotEmpty, reason: badge.id);
      }
    }
  });

  test('Sans activité, aucun badge', () {
    final all = computeBadges(progress: const [], now: _now);
    expect(all, hasLength(15));
    expect(all.where((p) => p.earned), isEmpty);
  });

  test('Première phrase, puis une phrase de 5 images', () {
    final short = _p(progressTypeSentence, score: 2);
    expect(_badge('phrase1', [short]).earnedAt, short.date);
    expect(_badge('phrase5', [short]).earned, isFalse);
    final long = _p(progressTypeSentence, day: 2, score: 5);
    expect(_badge('phrase5', [short, long]).earnedAt, long.date);
  });

  test('7 routines le matin : celles du soir ne comptent pas', () {
    final six = [
      for (var day = 1; day <= 6; day++)
        _p(progressTypeRoutine, day: day, hour: 8),
    ];
    final evening = _p(progressTypeRoutine, day: 7, hour: 19);
    final almost = _badge('matin7', [...six, evening]);
    expect((almost.count, almost.earned), (6, false));
    final last = _p(progressTypeRoutine, day: 8, hour: 8);
    // L'ordre de la liste ne change rien.
    expect(_badge('matin7', [last, evening, ...six]).earnedAt, last.date);
  });

  test('Compter jusqu’à 10 : chaque nombre trouvé 3 fois de suite', () {
    final numbers = [for (var n = 1; n <= 10; n++) '$n'];
    Progress game(int day, {List<String> missed = const []}) =>
        _p(progressTypeCounting, day: day, found: numbers, missed: missed);
    expect(_badge('compter10', [game(1), game(2)]).count, 0);
    expect(
      _badge('compter10', [game(1), game(2), game(3)]).earnedAt,
      DateTime(2026, 12, 3, 15),
    );
    // Le 7 raté le deuxième jour repart de 0.
    final late = _badge('compter10', [
      game(1),
      game(2, missed: ['7']),
      game(3),
    ]);
    expect((late.count, late.earned), (9, false));
  });

  test('Les nombres de la fiche comptent sans les parties', () {
    final p = _badge(
      'compter10',
      const [],
      numbers: [for (var n = 1; n <= 10; n++) n],
    );
    expect(p.earnedAt, _now);
  });

  test('100 étoiles : le jour où le total est atteint', () {
    final games = [
      for (var day = 1; day <= 9; day++)
        for (var hour = 8; hour < 12; hour++)
          _p(progressTypeGame, day: day, hour: hour, stars: 3),
    ];
    final badge = _badge('etoiles100', games);
    expect(badge.count, 100);
    // 34 parties à 3 étoiles : la 2e du 9e jour.
    expect(badge.earnedAt, DateTime(2026, 12, 9, 9));
  });

  test('L’alphabet : les lettres arabes suffisent', () {
    final p = _badge('lettres_toutes', const []);
    expect(p.earned, isFalse);
    expect(p.target, greaterThan(20));
  });

  test('La frise : jours récents d’abord, phrases une seule fois', () {
    final days = buildAlbum(
      progress: [
        _p(progressTypeSentence, name: 'Je veux manger'),
        _p(progressTypeSentence, day: 2, name: 'je veux manger'),
        _p(progressTypeRoutine, day: 2, hour: 8, name: 'Matin'),
        _p(progressTypeRoutine, day: 2, hour: 9, name: 'Matin'),
      ],
      drawings: [
        Drawing(
          id: 'd1',
          image: 'data:image/png;base64,AAAA',
          kind: Drawing.kindFree,
          createdAt: DateTime(2026, 12, 3, 11),
        ),
      ],
      earned: [
        ChildBadge(id: 'dessin1', earnedAt: DateTime(2026, 12, 3, 11)),
        // Badge d'une autre version de l'app : ignoré.
        ChildBadge(id: 'inconnu', earnedAt: DateTime(2026, 12, 3)),
      ],
    );
    expect([for (final d in days) d.day.day], [3, 2, 1]);
    expect(
      [for (final e in days.first.entries) e.kind],
      [AlbumKind.badge, AlbumKind.drawing],
    );
    expect(days[1].entries, hasLength(1)); // la routine, une seule fois
    expect(days[2].of(AlbumKind.sentence), hasLength(1));
  });

  test('ChildBadge : toMap / fromMap', () {
    final badge = ChildBadge(id: 'dessin1', earnedAt: _now);
    final back = ChildBadge.fromMap('dessin1', badge.toMap());
    expect((back.earnedAt, back.seenByParent), (_now, false));
  });
}
