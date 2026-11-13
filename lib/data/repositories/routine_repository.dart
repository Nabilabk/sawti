import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/routine.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';

/// Les routines d'un enfant, dans
/// `parents/{parentId}/children/{childId}/routines`.
/// Une copie est gardée dans le cache Hive (clé = id de l'enfant), et les
/// écritures passent par [SyncService] pour marcher sans Internet.
class RoutineRepository {
  RoutineRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  CollectionReference<Map<String, dynamic>> _routines(String childId) {
    return _firestore
        .collection('parents')
        .doc(parentId)
        .collection('children')
        .doc(childId)
        .collection('routines');
  }

  /// Les routines de l'enfant, du matin au soir, puis par nom. D'abord
  /// celles du cache Hive, puis celles de Firestore à chaque changement.
  Stream<List<Routine>> watchRoutines(String childId) {
    final moments = routineMoments.keys.toList();
    return cacheThenRemote(
      cached: _cache.read<Routine>(LocalCache.routinesBox, childId),
      remote: _routines(childId).snapshots().map((snapshot) {
        final list = snapshot.docs
            .map((doc) => Routine.fromMap(doc.id, doc.data()))
            .toList();
        list.sort((a, b) {
          final byMoment = moments
              .indexOf(a.moment)
              .compareTo(moments.indexOf(b.moment));
          return byMoment != 0 ? byMoment : a.name.compareTo(b.name);
        });
        return (items: list, fromCache: snapshot.metadata.isFromCache);
      }),
      save: (list) => _cache.write(LocalCache.routinesBox, childId, list),
    );
  }

  /// Crée la routine si son id est vide, sinon la remplace.
  Future<void> saveRoutine(String childId, Routine routine) {
    final collection = _routines(childId);
    final doc = routine.id.isEmpty
        ? collection.doc()
        : collection.doc(routine.id);
    return _sync.write([WriteOp.set(doc.path, routine.toMap())]);
  }

  /// Enregistre le nombre d'étapes faites aujourd'hui (marche sans
  /// Internet, envoyé au retour de la connexion).
  Future<void> saveProgress(String childId, String routineId, int steps) {
    return _sync.write([
      WriteOp.update(_routines(childId).doc(routineId).path, {
        'avancement': {'date': routineDay(DateTime.now()), 'etapes': steps},
      }),
    ]);
  }

  Future<void> deleteRoutine(String childId, String routineId) {
    return _sync.write([
      WriteOp.delete(_routines(childId).doc(routineId).path),
    ]);
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final routineRepositoryProvider = Provider<RoutineRepository?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return RoutineRepository(
    FirebaseFirestore.instance,
    user.uid,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les routines de l'enfant actif (liste vide s'il n'y en a pas).
final routinesProvider = StreamProvider<List<Routine>>((ref) {
  final repository = ref.watch(routineRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchRoutines(childId);
});
