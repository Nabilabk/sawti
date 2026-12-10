import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/sensory_settings.dart';
import 'package:autism_app/data/seed/scenes.dart';
import 'package:autism_app/features/games/game_recommendation.dart';
import 'package:autism_app/features/games/game_type.dart';
import 'package:autism_app/data/models/home_layout.dart';
import 'package:autism_app/features/games/mirror/face_watcher.dart';
import 'package:autism_app/features/games/mirror/mirror_game_screen.dart';
import 'package:autism_app/features/games/music/music_data.dart';
import 'package:autism_app/features/home/home_cards.dart';
import 'package:autism_app/app/router.dart';
import 'package:autism_app/features/games/puzzle/puzzle_game.dart';
import 'package:autism_app/features/games/seek/seek_find_screen.dart';

Progress _game(String name, int stars, DateTime date) => Progress(
  id: '',
  type: progressTypeGame,
  name: name,
  score: stars * 3,
  stars: stars,
  date: date,
);

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

Object? _key(Map<String, dynamic> json, String key) {
  Object? node = json;
  for (final part in key.split('.')) {
    if (node is! Map<String, dynamic>) return null;
    node = node[part];
  }
  return node;
}

void main() {
  group('Puzzle', () {
    test('2/4 pièces au niveau 1, 6 au niveau 2, 9 au niveau 3', () {
      expect(puzzlePiecesForLevel(1), [2, 4]);
      expect(puzzlePiecesForLevel(2), [6]);
      expect(puzzlePiecesForLevel(3), [9]);
      for (final count in [2, 4, 6, 9]) {
        final (:cols, :rows) = puzzleGrid(count);
        expect(cols * rows, count);
      }
    });

    test('le cadre et les pièces tiennent sur téléphone et tablette', () {
      for (final size in const [
        Size(320, 480),
        Size(400, 700),
        Size(800, 400),
        Size(1200, 800),
      ]) {
        for (final count in [2, 4, 6, 9]) {
          final (:cols, :rows) = puzzleGrid(count);
          final layout = PuzzleLayout.compute(size, cols: cols, rows: rows);
          final area = Offset.zero & size;
          expect(layout.piece, greaterThan(40), reason: '$size $count');
          expect(layout.homes, hasLength(count));
          expect(
            area.inflate(0.5).contains(layout.frame.bottomRight),
            isTrue,
            reason: '$size $count',
          );
          for (final home in layout.homes) {
            final piece = home & Size.square(layout.piece);
            expect(area.inflate(0.5).contains(piece.bottomRight), isTrue);
            // Les pièces mélangées ne cachent pas le cadre.
            expect(
              piece.deflate(0.5).overlaps(layout.frame),
              isFalse,
              reason: '$size $count',
            );
          }
        }
      }
    });

    test('score : 10 moins les erreurs, jamais négatif', () {
      expect(puzzleScore(0), 10);
      expect(puzzleScore(3), 7);
      expect(puzzleScore(40), 0);
    });
  });

  group('Coin musique', () {
    test('a son propre espace, hors du menu des jeux', () {
      expect(GameType.menuGames, isNot(contains(GameType.music)));
      expect(homeCardInfo(HomeCard.music).route, AppRoutes.music);
      // Un enfant dont l'accueil a été enregistré avant : la carte arrive
      // à la fin, affichée.
      final layout = HomeLayout.fromMap({
        'ordre': ['communication', 'games'],
      });
      expect(layout.visible, contains(HomeCard.music));
    });

    test('2, 3 puis 4 sons, jamais deux fois le même de suite', () {
      for (final instrument in Instrument.values) {
        for (var level = 1; level <= 3; level++) {
          for (var seed = 0; seed < 30; seed++) {
            final rounds = buildRepeatRounds(
              level: level,
              random: Random(seed),
              soundCount: instrument.soundCount,
            );
            expect(rounds, hasLength(repeatRoundsPerGame));
            for (final round in rounds) {
              expect(round, hasLength(level + 1));
              for (var i = 1; i < round.length; i++) {
                expect(round[i], isNot(round[i - 1]));
              }
              expect(
                round.every((n) => n >= 0 && n < instrument.soundCount),
                isTrue,
                reason: instrument.name,
              );
            }
          }
        }
      }
    });

    test('les sons de chaque instrument sont dans l’app', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final instrument in Instrument.values) {
        expect(instrument.soundCount, instrument.melodic ? 8 : 4);
        for (var i = 0; i < instrument.soundCount; i++) {
          final asset = instrument.asset(i);
          expect(File(asset).existsSync(), isTrue, reason: asset);
          expect(
            pubspec,
            contains('- ${asset.substring(0, asset.lastIndexOf('/') + 1)}'),
          );
        }
      }
      for (final melody in melodies) {
        expect(melody.notes, isNotEmpty);
        expect(melody.notes.every((n) => n < XyloNote.values.length), isTrue);
      }
    });
  });

  group('Miroir des émotions', () {
    test('chaque niveau : ses défis, plus 2 du niveau d\'avant', () {
      for (var level = 1; level <= 3; level++) {
        for (var seed = 0; seed < 40; seed++) {
          final steps = buildMirrorChallenges(
            level: level,
            random: Random(seed),
          );
          expect(steps, hasLength(3 + level));
          final challenges = [for (final s in steps) s.challenge];
          expect(challenges.toSet(), hasLength(steps.length));
          final own = challenges.where((c) => c.level == level).length;
          expect(own, level == 1 ? 4 : steps.length - 2);
          expect(
            challenges.every((c) => c.level == level || c.level == level - 1),
            isTrue,
          );
        }
      }
    });

    test('les parties ne se ressemblent pas', () {
      String game(int seed) => buildMirrorChallenges(
        level: 2,
        random: Random(seed),
      ).map((s) => '${s.challenge.id}${s.variant}').join();
      expect(
        {for (var seed = 0; seed < 20; seed++) game(seed)}.length,
        greaterThan(15),
      );
    });

    test('la caméra doit vraiment voir l\'expression', () {
      const neutral = FaceReading(
        smiling: 0.1,
        leftEyeOpen: 0.95,
        rightEyeOpen: 0.95,
        mouthOpen: 0.01,
        mouthCornersDown: 0,
        headTilt: 0,
        headPitch: 0,
      );
      // Un visage neutre ne réussit que « calme ».
      for (final c in MirrorChallenge.values) {
        expect(c.matches(neutral), c == MirrorChallenge.calm, reason: c.id);
      }
      // Rien de lu par la caméra : rien n'est réussi.
      for (final c in MirrorChallenge.values) {
        expect(c.matches(const FaceReading()), isFalse, reason: c.id);
      }
      const cases = {
        MirrorChallenge.smile: FaceReading(smiling: 0.9),
        MirrorChallenge.closedEyes: FaceReading(
          leftEyeOpen: 0.05,
          rightEyeOpen: 0.1,
        ),
        MirrorChallenge.openMouth: FaceReading(mouthOpen: 0.12),
        MirrorChallenge.surprised: FaceReading(
          smiling: 0.05,
          leftEyeOpen: 0.95,
          rightEyeOpen: 0.95,
          mouthOpen: 0.08,
        ),
        MirrorChallenge.sleepy: FaceReading(
          leftEyeOpen: 0.1,
          rightEyeOpen: 0.1,
          headTilt: -20,
        ),
        MirrorChallenge.curious: FaceReading(
          leftEyeOpen: 0.9,
          rightEyeOpen: 0.9,
          headTilt: 22,
        ),
        MirrorChallenge.wink: FaceReading(leftEyeOpen: 0.05, rightEyeOpen: 0.9),
        MirrorChallenge.yawn: FaceReading(
          leftEyeOpen: 0.2,
          rightEyeOpen: 0.2,
          mouthOpen: 0.15,
        ),
        MirrorChallenge.sad: FaceReading(
          smiling: 0.05,
          mouthOpen: 0.01,
          mouthCornersDown: 0.03,
        ),
        MirrorChallenge.angry: FaceReading(
          smiling: 0.05,
          leftEyeOpen: 0.4,
          rightEyeOpen: 0.45,
          mouthOpen: 0.01,
        ),
        MirrorChallenge.smileClosedEyes: FaceReading(
          smiling: 0.9,
          leftEyeOpen: 0.1,
          rightEyeOpen: 0.1,
        ),
      };
      for (final MapEntry(key: challenge, value: face) in cases.entries) {
        expect(challenge.matches(face), isTrue, reason: challenge.id);
      }
      // Les deux yeux fermés ne sont pas un clin d'œil.
      expect(
        MirrorChallenge.wink.matches(
          const FaceReading(leftEyeOpen: 0.05, rightEyeOpen: 0.05),
        ),
        isFalse,
      );
    });
  });

  group('Cherche et trouve', () {
    test('3 niveaux vraiment différents : facile, moyen, difficile', () {
      final easy = seekLevel(1);
      final medium = seekLevel(2);
      final hard = seekLevel(3);
      // Plus d'objets à trouver, et plus petits.
      expect([easy.count, medium.count, hard.count], [3, 5, 8]);
      expect(easy.scale, greaterThan(medium.scale));
      expect(medium.scale, greaterThan(hard.scale));
      // Facile : peu d'objets, éclairés, avec l'image.
      expect(easy.halo && easy.picture && easy.extras != null, isTrue);
      // Moyen : toute la scène, l'image encore là.
      expect(medium.halo || medium.extras != null, isFalse);
      expect(medium.picture, isTrue);
      // Difficile : le mot seulement, objets penchés, indice plus léger.
      expect(hard.picture, isFalse);
      expect(hard.tilt, greaterThan(0));
      expect(hard.hintSteps, lessThan(medium.hintSteps));
      expect(easy.guideDelay, lessThan(medium.guideDelay));
      expect(medium.guideDelay, lessThan(hard.guideDelay));
    });

    test('niveau 1 : les objets à trouver et 2 autres seulement', () {
      for (final scene in searchScenes) {
        final targets = buildSeekTargets(
          scene: scene,
          level: 1,
          random: Random(4),
        );
        final shown = seekVisibleObjects(
          scene: scene,
          targets: targets,
          level: 1,
        );
        expect(shown, hasLength(targets.length + 2), reason: scene.id);
        expect(shown, containsAll(targets));
        expect(
          seekVisibleObjects(scene: scene, targets: targets, level: 2),
          scene.objects,
        );
      }
    });

    test('5 scènes, objets dans la scène et qui ne se chevauchent pas', () {
      expect(searchScenes.map((s) => s.kind).toSet(), SceneKind.values.toSet());
      for (final scene in searchScenes) {
        expect(scene.objects.length, greaterThanOrEqualTo(8), reason: scene.id);
        expect(
          scene.objects.map((o) => o.id).toSet(),
          hasLength(scene.objects.length),
        );
        for (final o in scene.objects) {
          final half = o.size / 2;
          expect(o.x - half, greaterThanOrEqualTo(0), reason: o.id);
          expect(o.x + half, lessThanOrEqualTo(1), reason: o.id);
          // La hauteur est en fraction de la hauteur : taille × 4/3.
          final halfY = half * sceneAspectRatio;
          expect(o.y - halfY, greaterThanOrEqualTo(0), reason: o.id);
          expect(o.y + halfY, lessThanOrEqualTo(1), reason: o.id);
          // Toutes les images sont dans l'app : le jeu marche hors ligne.
          expect(o.image, startsWith('assets/'), reason: o.id);
          expect(File(o.image).existsSync(), isTrue, reason: o.image);
          expect(o.nameFr, isNotEmpty);
          expect(o.nameAr, isNotEmpty);
        }
        for (final (i, a) in scene.objects.indexed) {
          for (final b in scene.objects.skip(i + 1)) {
            final dx = (a.x - b.x).abs();
            final dy = (a.y - b.y).abs() / sceneAspectRatio;
            final apart =
                dx >= (a.size + b.size) / 2 || dy >= (a.size + b.size) / 2;
            expect(apart, isTrue, reason: '${scene.id}: ${a.id} / ${b.id}');
          }
        }
      }
    });

    test('3, 5 puis 8 objets différents à trouver', () {
      for (final scene in searchScenes) {
        for (var level = 1; level <= 3; level++) {
          final targets = buildSeekTargets(
            scene: scene,
            level: level,
            random: Random(level),
          );
          expect(targets, hasLength(const [3, 5, 8][level - 1]));
          expect(targets.toSet(), hasLength(targets.length));
        }
      }
    });

    test('un objet trouvé devient un pictogramme pour « Parler »', () {
      final object = searchScenes.first.objects.first;
      final pictogram = object.toPictogram();
      expect(pictogram.image, object.image);
      expect(pictogram.labelFr, object.labelFr);
      expect(pictogram.labelAr, object.labelAr);
    });
  });

  group('Salle des jeux', () {
    final games = [GameType.emotions, GameType.memory, GameType.puzzle];
    final today = DateTime(2026, 12, 13);

    test('recommande un jeu jamais joué', () {
      final progress = [
        _game('emotions', 3, DateTime(2026, 12, 10)),
        _game('memoire', 3, DateTime(2026, 12, 11)),
      ];
      expect(recommendGame(games, progress, today), GameType.puzzle);
    });

    test('ou un jeu à retravailler (peu d’étoiles)', () {
      final progress = [
        for (final game in ['emotions', 'memoire', 'puzzle'])
          for (var i = 0; i < 3; i++)
            _game(game, game == 'memoire' ? 1 : 3, DateTime(2026, 12, i + 1)),
        _game('emotions', 3, DateTime(2026, 12, 9)),
        _game('puzzle', 3, DateTime(2026, 12, 9)),
      ];
      // memoire : le moins joué ET à retravailler.
      expect(recommendGame(games, progress, today), GameType.memory);
    });

    test('le même jeu toute la journée', () {
      final first = recommendGame(games, const [], today);
      for (var i = 0; i < 5; i++) {
        expect(recommendGame(games, const [], today), first);
      }
      expect(recommendGame(const [], const [], today), isNull);
    });

    test('étoiles par jeu', () {
      final stars = starsByGame([
        _game('puzzle', 2, today),
        _game('puzzle', 3, today),
        _game('emotions', 1, today),
      ]);
      expect(stars, {'puzzle': 5, 'emotions': 1});
    });
  });

  group('Réglages', () {
    test('caméra du miroir et mascotte gardées', () {
      const settings = SensorySettings();
      expect(settings.cameraMiroir, isTrue);
      expect(settings.mascotte, Mascotte.chat);
      final saved = settings
          .copyWith(cameraMiroir: false, mascotte: Mascotte.aucune)
          .toMap();
      final restored = SensorySettings.fromMap(saved);
      expect(restored.cameraMiroir, isFalse);
      expect(restored.mascotte, Mascotte.aucune);
      expect(Mascotte.aucune.animation, isNull);
      for (final mascot in Mascotte.values.where((m) => m.animation != null)) {
        expect(File(mascot.animation!).existsSync(), isTrue);
      }
    });
  });

  for (final language in ['fr', 'ar']) {
    test('textes des nouveaux jeux ($language)', () {
      final games = _json('assets/translations/$language/games.json');
      final progress = _json('assets/translations/$language/progress.json');
      for (final game in [
        GameType.puzzle,
        GameType.mirror,
        GameType.music,
        GameType.seekFind,
      ]) {
        expect(_key(games, 'titles.${game.id}'), isA<String>());
        expect(_key(progress, 'games.${game.id}'), isA<String>());
      }
      for (final scene in searchScenes) {
        expect(_key(games, scene.titleKey), isA<String>(), reason: scene.id);
      }
      for (final note in XyloNote.values) {
        expect(_key(games, note.nameKey), isA<String>());
      }
      for (final melody in melodies) {
        expect(_key(games, melody.titleKey), isA<String>());
      }
      for (final instrument in Instrument.values) {
        expect(_key(games, instrument.labelKey), isA<String>());
      }
      for (final percussion in Percussion.values) {
        expect(_key(games, percussion.nameKey), isA<String>());
      }
      for (final challenge in MirrorChallenge.values) {
        for (var v = 0; v < MirrorChallenge.variants; v++) {
          final key = challenge.instructionKey(v);
          expect(_key(games, key), isA<String>(), reason: key);
        }
      }
      expect(_key(games, 'music.space'), isA<String>());
      expect(_key(games, 'seek.objects'), contains('{count}'));
      for (var level = 1; level <= 3; level++) {
        expect(_key(games, 'seek.levels.$level'), isA<String>());
      }
    });
  }
}
