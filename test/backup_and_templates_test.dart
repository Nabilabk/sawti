import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/backup/child_backup.dart';
import 'package:autism_app/data/seed/base_pictograms.dart';
import 'package:autism_app/data/seed/routine_templates.dart';

void main() {
  group('Modèles de routines', () {
    test('Il y a 4 modèles (matin, soir, école, bain)', () {
      expect(
        [for (final t in routineTemplates) t.id],
        ['matin', 'soir', 'ecole', 'bain'],
      );
    });

    test('Chaque étape est un pictogramme de base', () {
      final ids = {for (final p in basePictograms) p.id};
      for (final template in routineTemplates) {
        for (final step in template.steps) {
          expect(ids, contains(step.pictogramId), reason: template.id);
        }
      }
    });

    test('Seuls les pictogrammes manquants sont ajoutés, une seule fois', () {
      final bain = routineTemplates.firstWhere((t) => t.id == 'bain');
      final missing = bain.missingPictograms({'toilettes', 'bain'});
      expect(
        [for (final p in missing) p.id],
        ['pyjama', 'se_brosser_les_dents'],
      );
      expect(bain.toRoutine('Bain').name, 'Bain');
      expect(bain.toRoutine('Bain').id, isEmpty);
    });
  });

  group('Sauvegarde JSON', () {
    final date = DateTime.utc(2026, 11, 20, 9, 30);
    final backup = ChildBackup(
      child: const {
        'firstName': 'Lina',
        'age': 6,
        'language': 'ar',
        'profil': {'avatar': 'chat', 'couleurPreferee': 'vert'},
      },
      collections: {
        'pictograms': {
          'manger': {'labelFr': 'manger', 'image': 'assets/pictograms/m.webp'},
        },
        'routines': {
          'r1': {
            'name': 'Matin',
            'steps': [
              {'pictogramId': 'manger', 'durationMinutes': 5, 'storyId': 's1'},
            ],
          },
        },
        'stories': {
          's1': {
            'titreFr': 'Chez le médecin',
            'creeLe': Timestamp.fromDate(date),
          },
        },
        'progress': {
          'p1': {
            'type': 'jeu',
            'nom': 'emotions',
            'date': Timestamp.fromDate(date),
          },
        },
      },
    );

    test('Aller-retour : les dates redeviennent des Timestamp', () {
      final back = ChildBackup.fromJson(backup.toJson());
      expect(back.firstName, 'Lina');
      expect(back.count('pictograms'), 1);
      expect(back.count('progress'), 1);
      final when = back.collections['progress']!['p1']!['date'];
      expect(when, isA<Timestamp>());
      expect((when as Timestamp).toDate().toUtc(), date);
      expect(back.collections['routines']!['r1']!['steps'], [
        {'pictogramId': 'manger', 'durationMinutes': 5, 'storyId': 's1'},
      ]);
    });

    test('La restauration crée un nouvel enfant sans thérapeute', () {
      final ops = ChildBackup.fromJson(backup.toJson())
          .restoreOps('parentB', 'nouveau');
      expect(ops.first.path, 'parents/parentB/children/nouveau');
      expect(ops.first.data!['therapeutes'], isEmpty);
      final paths = {for (final op in ops) op.path};
      expect(paths, contains('parents/parentB/children/nouveau/stories/s1'));
      expect(
        paths,
        contains('parents/parentB/children/nouveau/pictograms/manger'),
      );
      expect(ops.length, 5);
    });

    test('Un fichier qui n’est pas une sauvegarde est refusé', () {
      expect(
        () => ChildBackup.fromJson('{"format": "autre"}'),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => ChildBackup.fromJson('pas du json'),
        throwsA(isA<BackupException>()),
      );
      expect(
        () => ChildBackup.fromJson(
          '{"format": "sawti-enfant", "version": 99, "enfant": {"firstName": "A"}}',
        ),
        throwsA(
          isA<BackupException>().having((e) => e.reason, 'reason', 'version'),
        ),
      );
    });
  });
}
