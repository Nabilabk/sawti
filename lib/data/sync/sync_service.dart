import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/monitoring.dart';
import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';

/// Une écriture Firestore à faire : créer/remplacer (`set`), modifier
/// quelques champs (`update`) ou supprimer (`delete`) le document [path].
///
/// Toutes les écritures sont « rejouables » : les envoyer deux fois donne
/// le même résultat. C'est ce qui permet de les renvoyer sans risque après
/// une coupure.
class WriteOp {
  const WriteOp.set(this.path, Map<String, dynamic> this.data) : kind = 'set';
  const WriteOp.update(this.path, Map<String, dynamic> this.data)
    : kind = 'update';
  const WriteOp.delete(this.path) : kind = 'delete', data = null;

  /// Ajoute des nombres à des champs (chemins avec des points, par exemple
  /// `jours.2.etoiles`), en créant le document s'il n'existe pas. Les
  /// valeurs qui ne sont pas des nombres sont simplement écrites.
  ///
  /// Seule écriture qui n'est pas rejouable : envoyée deux fois (coupure
  /// juste après l'envoi), elle compte deux fois. Réservée aux agrégats
  /// (`stats`), qui peuvent être recalculés depuis les progrès.
  const WriteOp.increment(this.path, Map<String, dynamic> this.data)
    : kind = 'increment';

  const WriteOp._(this.kind, this.path, this.data);

  final String kind;

  /// Chemin complet, par exemple `parents/abc/children/xyz`.
  final String path;
  final Map<String, dynamic>? data;

  /// Version rangée dans Hive (Hive ne connaît pas `Timestamp`).
  Map<String, dynamic> toStorable() => {
    'kind': kind,
    'path': path,
    if (data != null) 'data': _encode(data),
  };

  factory WriteOp.fromStorable(Map<dynamic, dynamic> map) {
    final data = map['data'];
    return WriteOp._(
      map['kind'] as String,
      map['path'] as String,
      data == null ? null : Map<String, dynamic>.from(_decode(data) as Map),
    );
  }

  /// Les dates deviennent `{'__date': millisecondes}` pour Hive.
  static dynamic _encode(dynamic value) {
    if (value is Timestamp) {
      return {'__date': value.millisecondsSinceEpoch};
    }
    if (value is DateTime) return {'__date': value.millisecondsSinceEpoch};
    if (value is Map) {
      return {for (final e in value.entries) e.key as String: _encode(e.value)};
    }
    if (value is List) return [for (final item in value) _encode(item)];
    return value;
  }

  static dynamic _decode(dynamic value) {
    if (value is Map) {
      if (value.length == 1 && value['__date'] is int) {
        return Timestamp.fromMillisecondsSinceEpoch(value['__date'] as int);
      }
      return <String, dynamic>{
        for (final e in value.entries) e.key as String: _decode(e.value),
      };
    }
    if (value is List) return [for (final item in value) _decode(item)];
    return value;
  }
}

/// Envoie une liste d'écritures à Firestore, en une seule fois.
typedef Committer = Future<void> Function(List<WriteOp> ops);

/// Les écritures hors ligne et leur synchronisation.
///
/// 1. [write] range d'abord les écritures dans la boîte Hive `pending`,
///    avec le drapeau `aSynchroniser`, puis les donne à Firestore, qui met
///    tout de suite l'écran à jour (même sans Internet).
/// 2. Quand le serveur confirme, l'entrée est retirée de la boîte.
/// 3. Si l'app est fermée avant, [flush] renvoie tout ce qui attend, dans
///    l'ordre, au prochain démarrage ou au retour d'Internet.
class SyncService {
  SyncService(this._commit, {Stream<bool>? online}) {
    _onlineSubscription = online?.listen((isOnline) {
      if (isOnline) unawaited(flush());
    });
  }

  static const String boxName = LocalCache.pendingBox;

  /// Firestore refuse plus de 500 écritures par lot.
  static const int maxOpsPerEntry = 450;

  final Committer _commit;
  StreamSubscription<bool>? _onlineSubscription;

  /// Entrées déjà données à Firestore pendant cette session : Firestore
  /// les garde et les enverra lui-même, inutile de les renvoyer.
  final Set<dynamic> _inFlight = {};

  bool _flushing = false;

  Box<dynamic>? get _box =>
      Hive.isBoxOpen(boxName) ? Hive.box<dynamic>(boxName) : null;

  /// Nombre d'écritures pas encore confirmées par le serveur.
  int get pendingCount => _box?.length ?? 0;

  /// [pendingCount] à chaque changement.
  Stream<int> watchPendingCount() async* {
    final box = _box;
    yield pendingCount;
    if (box == null) return;
    yield* box.watch().map((_) => box.length);
  }

  /// Enregistre [ops] et les envoie. N'attend PAS la réponse du serveur :
  /// sans Internet, l'app continue normalement.
  Future<void> write(List<WriteOp> ops) async {
    for (var start = 0; start < ops.length; start += maxOpsPerEntry) {
      final chunk = ops.sublist(
        start,
        start + maxOpsPerEntry > ops.length
            ? ops.length
            : start + maxOpsPerEntry,
      );
      final box = _box;
      if (box == null) {
        // Pas de cache (tests, aperçu) : envoi direct, sans file d'attente.
        unawaited(_commit(chunk).catchError(_logError));
        continue;
      }
      final key = await box.add({
        'aSynchroniser': true,
        'creeLe': DateTime.now().millisecondsSinceEpoch,
        'ops': [for (final op in chunk) op.toStorable()],
      });
      _send(key, chunk);
    }
  }

  /// Renvoie, dans l'ordre, tout ce qui attend encore.
  Future<void> flush() async {
    final box = _box;
    if (box == null || _flushing) return;
    _flushing = true;
    try {
      final keys = box.keys.toList()..sort(_compareKeys);
      for (final key in keys) {
        if (_inFlight.contains(key)) continue;
        final entry = box.get(key);
        if (entry is! Map) {
          await box.delete(key);
          continue;
        }
        final ops = [
          for (final op in entry['ops'] as List)
            WriteOp.fromStorable(op as Map),
        ];
        _send(key, ops);
      }
    } finally {
      _flushing = false;
    }
  }

  void _send(dynamic key, List<WriteOp> ops) {
    _inFlight.add(key);
    _commit(ops).then(
      (_) async {
        _inFlight.remove(key);
        await _box?.delete(key);
      },
      onError: (Object error) async {
        _inFlight.remove(key);
        if (_isPermanent(error)) {
          // Refusée par le serveur (règles, document absent) : la renvoyer
          // ne changerait rien, on l'abandonne.
          _logError(error);
          await _box?.delete(key);
        }
        // Sinon (réseau) : elle reste et sera renvoyée par [flush].
      },
    );
  }

  static bool _isPermanent(Object error) {
    if (error is! FirebaseException) return false;
    return const {
      'permission-denied',
      'invalid-argument',
      'not-found',
      'failed-precondition',
      'unauthenticated',
    }.contains(error.code);
  }

  static int _compareKeys(dynamic a, dynamic b) {
    if (a is int && b is int) return a.compareTo(b);
    return '$a'.compareTo('$b');
  }

  static void _logError(Object error) {
    Monitoring.reportError(
      error,
      null,
      reason: 'Écriture Firestore abandonnée',
    );
  }

  void dispose() {
    _onlineSubscription?.cancel();
  }
}

/// Envoie les écritures avec un lot Firestore (tout ou rien).
Committer firestoreCommitter(FirebaseFirestore firestore) {
  return (ops) {
    final batch = firestore.batch();
    for (final op in ops) {
      final doc = firestore.doc(op.path);
      switch (op.kind) {
        case 'set':
          batch.set(doc, op.data!);
        case 'update':
          batch.update(doc, op.data!);
        case 'delete':
          batch.delete(doc);
        case 'increment':
          batch.set(doc, incrementTree(op.data!), SetOptions(merge: true));
      }
    }
    return batch.commit();
  };
}

/// Transforme `{'jours.2.etoiles': 3}` en `{'jours': {'2': {'etoiles':
/// FieldValue.increment(3)}}}` : avec `merge`, Firestore fusionne les
/// sous-champs au lieu de remplacer `jours`.
Map<String, dynamic> incrementTree(Map<String, dynamic> flat) {
  final tree = <String, dynamic>{};
  for (final MapEntry(:key, :value) in flat.entries) {
    final parts = key.split('.');
    var node = tree;
    for (final part in parts.take(parts.length - 1)) {
      node = node.putIfAbsent(
        part,
        () => <String, dynamic>{},
      ) as Map<String, dynamic>;
    }
    node[parts.last] = value is num ? FieldValue.increment(value) : value;
  }
  return tree;
}

bool _isOnline(List<ConnectivityResult> results) =>
    results.any((result) => result != ConnectivityResult.none);

/// `true` quand l'appareil a un réseau (Wi-Fi, données mobiles...).
final connectivityProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  try {
    yield _isOnline(await connectivity.checkConnectivity());
  } catch (_) {
    yield true;
  }
  yield* connectivity.onConnectivityChanged.map(_isOnline);
});

/// Le service de synchronisation. Il n'envoie rien tant que personne
/// n'est connecté : Firestore refuserait les écritures et elles seraient
/// perdues.
final syncServiceProvider = Provider<SyncService>((ref) {
  final userId = ref.watch(authStateProvider.select((user) => user.value?.uid));
  final service = SyncService(
    firestoreCommitter(FirebaseFirestore.instance),
    online: userId == null
        ? null
        : Connectivity().onConnectivityChanged.map(_isOnline),
  );
  // Ce qui attend depuis la dernière session part tout de suite.
  if (userId != null) unawaited(service.flush());
  ref.onDispose(service.dispose);
  return service;
});

/// Nombre d'écritures en attente d'envoi.
final pendingWritesProvider = StreamProvider<int>((ref) {
  return ref.watch(syncServiceProvider).watchPendingCount();
});
