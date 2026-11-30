import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../models/emotion_level.dart';
import '../models/mood.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import 'progress_repository.dart' show ChildKey;
import '../../core/constants/collections.dart';

/// Les humeurs d'un enfant, une par jour, dans
/// `parents/{parentId}/children/{childId}/moods/{date}`, et les niveaux du
/// thermomètre des émotions (plusieurs par jour), dans
/// `parents/{parentId}/children/{childId}/moods/thermo_{ms}`.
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
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.moods);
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
      // Les niveaux du thermomètre sont aussi dans `moods` : on les ignore
      // ici pour ne pas fausser les humeurs du jour.
      final list = snapshot.docs
          .where((doc) => !EmotionLevel.isLevelDoc(doc.id, doc.data()))
          .map((doc) => Mood.fromMap(doc.id, doc.data()))
          .toList();
      list.sort((a, b) => b.date.compareTo(a.date));
      return list;
    });
  }

  /// Enregistre un niveau du thermomètre (1 à 5) avec son heure. Plusieurs
  /// niveaux par jour sont possibles. Hors ligne, envoyé au retour du
  /// réseau.
  Future<EmotionLevel> recordLevel({
    required String childId,
    required int level,
    DateTime? time,
  }) async {
    final now = time ?? DateTime.now();
    final entry = EmotionLevel(
      id: '$thermometerDocPrefix${now.millisecondsSinceEpoch}',
      level: level.clamp(1, 5),
      time: now,
    );
    final path = _moods(childId).doc(entry.id).path;
    await _sync.write([WriteOp.set(path, entry.toMap())]);
    return entry;
  }

  /// Tous les niveaux du thermomètre, du plus récent au plus ancien (pour
  /// les statistiques).
  Stream<List<EmotionLevel>> watchLevels(String childId) {
    return _moods(childId)
        .where('type', isEqualTo: thermometerType)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => EmotionLevel.fromMap(doc.id, doc.data()))
              .toList();
          list.sort((a, b) => b.time.compareTo(a.time));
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

/// Les niveaux du thermomètre de l'enfant actif (liste vide sans enfant).
final emotionLevelsProvider = StreamProvider<List<EmotionLevel>>((ref) {
  final repository = ref.watch(moodRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchLevels(childId);
});

/// Les niveaux du thermomètre d'un enfant précis (parent ou thérapeute),
/// pour les statistiques de Nabila.
final childEmotionLevelsProvider =
    StreamProvider.family<List<EmotionLevel>, ChildKey>((ref, key) {
      final user = ref.watch(authStateProvider).value;
      if (user == null) return Stream.value(const []);
      return MoodRepository(
        FirebaseFirestore.instance,
        // Vide : un enfant du parent connecté.
        key.parentId.isEmpty ? user.uid : key.parentId,
        ref.watch(syncServiceProvider),
      ).watchLevels(key.childId);
    });
