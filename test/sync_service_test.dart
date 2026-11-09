import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:autism_app/data/local/hive_adapters.dart';
import 'package:autism_app/data/local/local_cache.dart';
import 'package:autism_app/data/sync/sync_service.dart';

/// Faux Firestore : garde chaque envoi et le laisse en attente jusqu'à ce
/// que le test dise « réussi » ou « échoué ».
class FakeServer {
  final sent = <List<WriteOp>>[];
  final _replies = <Completer<void>>[];

  Future<void> commit(List<WriteOp> ops) {
    sent.add(ops);
    final reply = Completer<void>();
    _replies.add(reply);
    return reply.future;
  }

  void succeed(int index) => _replies[index].complete();
  void fail(int index, String code) => _replies[index].completeError(
    FirebaseException(plugin: 'cloud_firestore', code: code),
  );
}

void main() {
  late Directory dir;
  late FakeServer server;
  late SyncService sync;

  Box<dynamic> pending() => Hive.box<dynamic>(SyncService.boxName);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('sawti_sync_test');
    Hive.init(dir.path);
    registerHiveAdapters();
    await LocalCache.openBoxes();
    server = FakeServer();
    sync = SyncService(server.commit);
  });

  tearDown(() async {
    sync.dispose();
    await Hive.deleteFromDisk();
    await dir.delete(recursive: true);
  });

  test("L'écriture est gardée avec aSynchroniser jusqu'à la réponse", () async {
    await sync.write([
      const WriteOp.set('parents/p/children/c', {'firstName': 'Lina'}),
    ]);

    expect(server.sent, hasLength(1));
    final entry = pending().values.single as Map;
    expect(entry['aSynchroniser'], isTrue);

    server.succeed(0);
    await pumpEventQueue();
    expect(pending().isEmpty, isTrue);
  });

  test(
    'Sans Internet, rien ne bloque et tout est renvoyé dans l\'ordre',
    () async {
      await sync.write([
        const WriteOp.set('a/1', {'n': 1}),
      ]);
      await sync.write([const WriteOp.delete('a/2')]);
      // Le réseau tombe : les deux envois échouent.
      server.fail(0, 'unavailable');
      server.fail(1, 'unavailable');
      await pumpEventQueue();
      expect(pending().length, 2);

      // Retour d'Internet.
      await sync.flush();
      expect(server.sent.skip(2).map((ops) => ops.single.path), ['a/1', 'a/2']);
      server.succeed(2);
      server.succeed(3);
      await pumpEventQueue();
      expect(pending().isEmpty, isTrue);
    },
  );

  test('Une écriture refusée par les règles est abandonnée', () async {
    await sync.write([const WriteOp.delete('interdit/1')]);
    server.fail(0, 'permission-denied');
    await pumpEventQueue();
    expect(pending().isEmpty, isTrue);
  });

  test("Une écriture déjà en cours d'envoi n'est pas renvoyée", () async {
    await sync.write([const WriteOp.delete('a/1')]);
    await sync.flush();
    expect(server.sent, hasLength(1));
  });

  test('Les dates survivent au passage par Hive', () async {
    final date = Timestamp.fromDate(DateTime(2026, 11, 10, 9));
    await sync.write([
      WriteOp.set('p/1', {
        'date': date,
        'liste': [
          {'date': date},
        ],
      }),
    ]);
    server.fail(0, 'unavailable');
    await pumpEventQueue();

    // Nouvelle session : on relit depuis Hive.
    final next = SyncService(server.commit);
    await next.flush();
    final data = server.sent.last.single.data!;
    expect(data['date'], date);
    expect((data['liste'] as List).single, {'date': date});
    next.dispose();
  });

  test('Un très gros lot est découpé (limite Firestore de 500)', () async {
    await sync.write([for (var i = 0; i < 1000; i++) WriteOp.delete('a/$i')]);
    expect(server.sent.map((ops) => ops.length), [450, 450, 100]);
  });
}
