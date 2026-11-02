import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../models/routine.dart';
import 'child_repository.dart';

/// Les routines d'un enfant, dans
/// `parents/{parentId}/children/{childId}/routines`.
class RoutineRepository {
  RoutineRepository(this._firestore, this.parentId);

  final FirebaseFirestore _firestore;
  final String parentId;

  CollectionReference<Map<String, dynamic>> _routines(String childId) {
    return _firestore
        .collection('parents')
        .doc(parentId)
        .collection('children')
        .doc(childId)
        .collection('routines');
  }

  /// Les routines de l'enfant, du matin au soir, puis par nom.
  Stream<List<Routine>> watchRoutines(String childId) {
    final moments = routineMoments.keys.toList();
    return _routines(childId).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => Routine.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) {
        final byMoment =
            moments.indexOf(a.moment).compareTo(moments.indexOf(b.moment));
        return byMoment != 0 ? byMoment : a.name.compareTo(b.name);
      });
      return list;
    });
  }

  /// Crée la routine si son id est vide, sinon la remplace.
  Future<void> saveRoutine(String childId, Routine routine) {
    final collection = _routines(childId);
    final doc =
        routine.id.isEmpty ? collection.doc() : collection.doc(routine.id);
    return doc.set(routine.toMap());
  }

  Future<void> deleteRoutine(String childId, String routineId) {
    return _routines(childId).doc(routineId).delete();
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final routineRepositoryProvider = Provider<RoutineRepository?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return RoutineRepository(FirebaseFirestore.instance, user.uid);
});

/// Les routines de l'enfant actif (liste vide s'il n'y en a pas).
final routinesProvider = StreamProvider<List<Routine>>((ref) {
  final repository = ref.watch(routineRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchRoutines(childId);
});
