import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:autism_app/data/local/hive_adapters.dart';
import 'package:autism_app/data/local/local_cache.dart';
import 'package:autism_app/data/models/child.dart';
import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/progress.dart';
import 'package:autism_app/data/models/routine.dart';

void main() {
  late Directory dir;
  const cache = LocalCache();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sawti_hive_test');
    Hive.init(dir.path);
    registerHiveAdapters();
    await LocalCache.openBoxes();
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  /// Ferme et rouvre les boîtes : les données sont relues depuis le disque,
  /// donc vraiment passées par les adaptateurs.
  Future<void> reopen() async {
    await Hive.close();
    Hive.init(dir.path);
    await LocalCache.openBoxes();
  }

  test(
    'Les quatre modèles sont relus à l\'identique depuis le disque',
    () async {
      final date = DateTime(2026, 11, 9, 8, 30);
      await cache.write(LocalCache.childrenBox, 'parent1', const [
        Child(id: 'lina', firstName: 'Lina', age: 6, language: 'ar'),
      ]);
      await cache.write(LocalCache.pictogramsBox, 'lina', const [
        Pictogram(
          id: 'manger',
          labelFr: 'manger',
          labelAr: 'أكل',
          image: 'assets/pictograms/manger.webp',
          category: 'besoins',
        ),
      ]);
      await cache.write(LocalCache.routinesBox, 'lina', const [
        Routine(
          id: 'r1',
          name: 'Matin',
          moment: 'matin',
          steps: [
            RoutineStep(pictogramId: 'manger', durationMinutes: 10),
            RoutineStep(pictogramId: 'dents', durationMinutes: 3),
          ],
          reminder: '07:30',
        ),
      ]);
      await cache.write(LocalCache.progressBox, 'lina', [
        Progress(
          id: 'p1',
          type: progressTypeGame,
          name: 'emotions',
          score: 8,
          stars: 2,
          date: date,
        ),
      ]);

      await reopen();

      final child = cache.read<Child>(LocalCache.childrenBox, 'parent1').single;
      expect(child.firstName, 'Lina');
      expect(child.age, 6);
      expect(child.language, 'ar');

      final picto = cache
          .read<Pictogram>(LocalCache.pictogramsBox, 'lina')
          .single;
      expect(picto.labelAr, 'أكل');
      expect(picto.category, 'besoins');

      final routine = cache
          .read<Routine>(LocalCache.routinesBox, 'lina')
          .single;
      expect(routine.name, 'Matin');
      expect(routine.steps.map((s) => s.pictogramId), ['manger', 'dents']);
      expect(routine.totalMinutes, 13);
      expect(routine.reminder, '07:30');

      final progress = cache
          .read<Progress>(LocalCache.progressBox, 'lina')
          .single;
      expect(progress.type, progressTypeGame);
      expect(progress.score, 8);
      expect(progress.stars, 2);
      expect(progress.date, date);
    },
  );

  test('La déconnexion vide tout le cache', () async {
    await cache.write(LocalCache.childrenBox, 'parent1', const [
      Child(id: 'lina', firstName: 'Lina', age: 6, language: 'fr'),
    ]);
    await cache.clear();
    expect(cache.read<Child>(LocalCache.childrenBox, 'parent1'), isEmpty);
  });

  test(
    "Supprimer un enfant oublie ses données, pas celles des autres",
    () async {
      const routine = Routine(id: 'r', name: 'Soir', moment: 'soir', steps: []);
      await cache.write(LocalCache.routinesBox, 'lina', const [routine]);
      await cache.write(LocalCache.routinesBox, 'adam', const [routine]);
      await cache.removeChild('lina');
      expect(cache.read<Routine>(LocalCache.routinesBox, 'lina'), isEmpty);
      expect(cache.read<Routine>(LocalCache.routinesBox, 'adam'), hasLength(1));
    },
  );

  group('cacheThenRemote', () {
    test(
      'affiche Hive tout de suite, puis Firestore, et réécrit Hive',
      () async {
        final remote = StreamController<RemoteList<String>>();
        final saved = <List<String>>[];
        final stream = cacheThenRemote<String>(
          cached: const ['ancien'],
          remote: remote.stream,
          save: (items) async => saved.add(items),
        );

        final values = <List<String>>[];
        final sub = stream.listen(values.add);
        await pumpEventQueue();
        expect(values, [
          ['ancien'],
        ]);

        remote.add((items: const ['nouveau'], fromCache: false));
        await pumpEventQueue();
        expect(values.last, ['nouveau']);
        expect(saved, [
          ['nouveau'],
        ]);

        await sub.cancel();
        unawaited(remote.close());
      },
    );

    test(
      "sans Internet, une première liste vide ne remplace pas Hive",
      () async {
        final remote = StreamController<RemoteList<String>>();
        final saved = <List<String>>[];
        final values = <List<String>>[];
        final sub = cacheThenRemote<String>(
          cached: const ['ancien'],
          remote: remote.stream,
          save: (items) async => saved.add(items),
        ).listen(values.add);

        remote.add((items: const [], fromCache: true));
        await pumpEventQueue();
        expect(values, [
          ['ancien'],
        ]);
        expect(saved, isEmpty);

        // Plus tard, une vraie liste vide (tout supprimé) est bien prise.
        remote.add((items: const [], fromCache: true));
        await pumpEventQueue();
        expect(values.last, isEmpty);

        await sub.cancel();
        unawaited(remote.close());
      },
    );

    test("fermer l'écran arrête tout de suite l'écoute Firestore", () async {
      var listening = true;
      final remote = StreamController<RemoteList<String>>(
        onCancel: () => listening = false,
      );
      final sub = cacheThenRemote<String>(
        cached: const ['ancien'],
        remote: remote.stream,
        save: (_) async {},
      ).listen((_) {});
      await pumpEventQueue();

      await sub.cancel();
      expect(listening, isFalse);
    });
  });
}
