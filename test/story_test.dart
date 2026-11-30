import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:autism_app/data/local/hive_adapters.dart';
import 'package:autism_app/data/local/local_cache.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/story.dart';
import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/repositories/story_repository.dart';
import 'package:autism_app/data/seed/stories.dart';

final _date = DateTime(2026, 11, 16, 10);

const _pages = [
  StoryPage(
    image: 'assets/pictograms/maison.webp',
    texteFr: 'Je suis à la maison.',
    texteAr: 'أنا في البيت.',
  ),
  StoryPage(
    image: 'https://static.arasaac.org/pictograms/2340/2340_500.png',
    texteFr: 'Je vais chez le médecin.',
    texteAr: 'أذهب إلى الطبيب.',
    audioUrl: 'data:audio/mp4;base64,AAAA',
  ),
];

Story _story() => Story(
  id: 's1',
  titreFr: 'Chez le médecin',
  titreAr: 'عند الطبيب',
  pages: _pages,
  creeLe: _date,
  modeleId: 'medecin',
);

void main() {
  group('Story', () {
    test('relue depuis Firestore, elle garde ses pages dans l\'ordre', () {
      final map = _story().toMap();
      expect(map['creeLe'], isA<Timestamp>());
      expect(map.containsKey('id'), isFalse);

      final copy = Story.fromMap('abc', map);
      expect(copy.id, 'abc');
      expect(copy.titreFr, 'Chez le médecin');
      expect(copy.titreAr, 'عند الطبيب');
      expect(copy.creeLe, _date);
      expect(copy.modeleId, 'medecin');
      expect(copy.pages.map((p) => p.texteFr), [
        'Je suis à la maison.',
        'Je vais chez le médecin.',
      ]);
      expect(copy.pages[1].hasVoice, isTrue);
      expect(copy.pages[0].hasVoice, isFalse);
    });

    test('la couverture est l\'image de la première page', () {
      expect(_story().cover, 'assets/pictograms/maison.webp');
      expect(
        Story(
          id: '',
          titreFr: 'Vide',
          titreAr: '',
          pages: const [],
          creeLe: _date,
        ).cover,
        isEmpty,
      );
    });

    test('le titre suit la langue, ou prend l\'autre s\'il manque', () {
      expect(_story().titre('fr'), 'Chez le médecin');
      expect(_story().titre('ar'), 'عند الطبيب');
      final frOnly = _story().copyWith(titreAr: '');
      expect(frOnly.titre('ar'), 'Chez le médecin');
      expect(frOnly.progressName, 'Chez le médecin');
    });

    test('une ancienne histoire à titre unique est relue en français', () {
      final story = Story.fromMap('old', {'titre': "J'ai acheté un oiseau"});
      expect(story.titreFr, "J'ai acheté un oiseau");
      expect(story.titreAr, isEmpty);
    });

    test('la phrase suit la langue demandée', () {
      expect(_pages[0].text('fr'), 'Je suis à la maison.');
      expect(_pages[0].text('ar'), 'أنا في البيت.');
    });

    test('un document incomplet donne des valeurs par défaut', () {
      final story = Story.fromMap('x', {
        'pages': [
          {'image': 'assets/pictograms/eau.webp'},
        ],
      });
      expect(story.titreFr, isEmpty);
      expect(story.titreAr, isEmpty);
      expect(story.modeleId, isEmpty);
      expect(story.pages.single.texteAr, isEmpty);
      expect(story.creeLe, DateTime.fromMillisecondsSinceEpoch(0));
    });

    test('sans modèle, le champ modeleId n\'est pas écrit', () {
      final map = _story().copyWith(modeleId: '').toMap();
      expect(map.containsKey('modeleId'), isFalse);
    });
  });

  test('une histoire trop lourde est repérée avant l\'envoi', () {
    final heavy = _story().copyWith(
      pages: [
        for (var i = 0; i < 7; i++)
          _pages[0].copyWith(image: 'data:image/jpeg;base64,${'A' * 150000}'),
      ],
    );
    expect(StoryRepository.sizeOf(_story()), lessThan(1024));
    expect(
      StoryRepository.sizeOf(heavy),
      greaterThan(StoryRepository.maxStoryBytes),
    );
  });

  test('le type « histoire » est reconnu dans les progrès', () {
    final progress = Progress.fromMap('p', {
      'type': progressTypeStory,
      'nom': 'Chez le médecin',
      'etoiles': 1,
    });
    expect(progress.isStory, isTrue);
    expect(progress.isGame, isFalse);
    expect(progress.isRoutine, isFalse);
  });

  group('cache Hive', () {
    late Directory dir;
    const cache = LocalCache();

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('sawti_story_test');
      Hive.init(dir.path);
      registerHiveAdapters();
      await LocalCache.openBoxes();
    });

    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    test('une histoire est relue à l\'identique depuis le disque', () async {
      await cache.write(LocalCache.storiesBox, 'lina', [_story()]);
      await Hive.close();
      Hive.init(dir.path);
      await LocalCache.openBoxes();

      final story = cache.read<Story>(LocalCache.storiesBox, 'lina').single;
      expect(story.id, 's1');
      expect(story.titreFr, 'Chez le médecin');
      expect(story.titreAr, 'عند الطبيب');
      expect(story.creeLe, _date);
      expect(story.modeleId, 'medecin');
      expect(story.pages, hasLength(2));
      expect(story.pages[1].texteAr, 'أذهب إلى الطبيب.');
      expect(story.pages[1].audioUrl, 'data:audio/mp4;base64,AAAA');
    });

    test("le lien d'une étape vers une histoire est gardé", () async {
      await cache.write(LocalCache.routinesBox, 'lina', const [
        Routine(
          id: 'r',
          name: 'Matin',
          moment: 'matin',
          steps: [
            RoutineStep(pictogramId: 'a', durationMinutes: 5, storyId: 's1'),
          ],
        ),
      ]);
      await Hive.close();
      Hive.init(dir.path);
      await LocalCache.openBoxes();
      final routine = cache.read<Routine>(LocalCache.routinesBox, 'lina');
      expect(routine.single.steps.single.storyId, 's1');
    });

    test('supprimer un enfant oublie aussi ses histoires', () async {
      await cache.write(LocalCache.storiesBox, 'lina', [_story()]);
      await cache.removeChild('lina');
      expect(cache.read<Story>(LocalCache.storiesBox, 'lina'), isEmpty);
    });
  });
  group('histoires modèles', () {
    test('5 modèles aux ids uniques', () {
      expect(storyTemplates, hasLength(5));
      expect(storyTemplates.map((t) => t.id).toSet(), hasLength(5));
    });

    test('chaque modèle a 5 à 7 pages, avec phrases FR et AR', () {
      for (final template in storyTemplates) {
        expect(
          template.pages.length,
          inInclusiveRange(5, 7),
          reason: template.id,
        );
        expect(template.titreFr, isNotEmpty);
        expect(template.titreAr, isNotEmpty);
        for (final page in template.pages) {
          expect(page.texteFr.trim(), isNotEmpty, reason: template.id);
          expect(page.texteAr.trim(), isNotEmpty, reason: template.id);
          expect(page.hasVoice, isFalse);
        }
      }
    });

    test('chaque image est un asset existant ou une image ARASAAC', () {
      final arasaac = RegExp(
        r'^https://static\.arasaac\.org/pictograms/(\d+)/\1_500\.png$',
      );
      for (final template in storyTemplates) {
        for (final page in template.pages) {
          if (page.image.startsWith('assets/')) {
            expect(File(page.image).existsSync(), isTrue, reason: page.image);
          } else {
            expect(arasaac.hasMatch(page.image), isTrue, reason: page.image);
          }
        }
      }
    });

    test("ajouté à l'enfant, un modèle garde son id d'origine", () {
      final template = storyTemplates.first;
      final story = template.toStory(now: _date);
      expect(story.id, isEmpty);
      expect(story.modeleId, template.id);
      expect(story.titreFr, template.titreFr);
      expect(story.titreAr, template.titreAr);
      expect(story.creeLe, _date);
      expect(story.pages, hasLength(template.pages.length));
    });

    test('un modèle tient dans un document Firestore', () {
      for (final template in storyTemplates) {
        expect(
          StoryRepository.sizeOf(template.toStory()),
          lessThan(StoryRepository.maxStoryBytes),
        );
      }
    });
  });

  group('étape de routine liée à une histoire', () {
    test('le lien est relu depuis Firestore', () {
      const step = RoutineStep(
        pictogramId: 'manger',
        durationMinutes: 5,
        storyId: 's1',
      );
      final copy = RoutineStep.fromMap(step.toMap());
      expect(copy.storyId, 's1');
      expect(copy.hasStory, isTrue);
    });

    test("sans histoire, le champ n'est pas écrit", () {
      const step = RoutineStep(pictogramId: 'manger', durationMinutes: 5);
      expect(step.toMap().containsKey('storyId'), isFalse);
      expect(RoutineStep.fromMap(step.toMap()).hasStory, isFalse);
    });
  });
}
