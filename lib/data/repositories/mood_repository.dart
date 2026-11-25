import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/mood.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';

/// Les humeurs d'un enfant, une par jour, dans
/// `parents/{parentId}/children/{childId}/moods/{date}`.
///
/// Les écritures passent par [SyncService] : une humeur choisie sans
/// Internet est envoyée au retour du réseau.
class MoodRepository {
  MoodRepository(this._firestore, this.parentId, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final SyncService _sync;

  CollectionReference<Map<String, dynamic>> _moods(String childId) {
    return _firestore
        .collection('parents')
        .doc(parentId)
        .collection('children')
        .doc(childId)
        .collection('moods');
  }

  /// Enregistre l'humeur du jour. Un deuxième choix le même jour remplace
  /// le premier.
  Future<Mood> record({
    required String childId,
    required String mood,
    DateTime? time,
  }) async {
    final now = time ?? DateTime.now();
    final entry = Mood(date: Mood.dateKey(now), mood: mood, time: now);
    final path = _moods(childId).doc(entry.date).path;
    await _sync.write([WriteOp.set(path, entry.toMap())]);
    return entry;
  }

  /// Toutes les humeurs de l'enfant, de la plus récente à la plus ancienne
  /// (pour les statistiques de l'écran Progrès).
  Stream<List<Mood>> watchAll(String childId) {
    return _moods(childId).snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => Mood.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final moodRepositoryProvider = Provider<MoodRepository?>((ref) {
  // Pour un co-parent : chez le parent qui a créé la fiche de l'enfant.
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return MoodRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(syncServiceProvider),
  );
});

/// Les humeurs de l'enfant actif (liste vide sans enfant actif).
final moodsProvider = StreamProvider<List<Mood>>((ref) {
  final repository = ref.watch(moodRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchAll(childId);
});
