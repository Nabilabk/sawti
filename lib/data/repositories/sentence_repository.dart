import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/local_cache.dart';
import '../models/sentence.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import '../../core/constants/collections.dart';

/// Les phrases d'un enfant, dans
/// `parents/{parentId}/children/{childId}/sentences/{id}`.
///
/// Même stratégie hors ligne que le reste : copie dans le cache Hive (une
/// liste de `Map`, clé = id de l'enfant) et écritures via [SyncService].
class SentenceRepository {
  SentenceRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  CollectionReference<Map<String, dynamic>> _sentences(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.sentences);
  }

  List<Sentence> _cached(String childId) => [
    for (final map in _cache.read<Map<dynamic, dynamic>>(
      LocalCache.sentencesBox,
      childId,
    ))
      Sentence.fromMap(map),
  ];

  /// Les phrases de l'enfant, les plus utilisées d'abord.
  Stream<List<Sentence>> watchSentences(String childId) {
    return cacheThenRemote(
      cached: _cached(childId),
      remote: _sentences(childId).snapshots().map((snapshot) {
        final list =
            snapshot.docs.map((doc) => Sentence.fromMap(doc.data())).toList()
              ..sort(byUse);
        return (items: list, fromCache: snapshot.metadata.isFromCache);
      }),
      save: (list) => _cache.write(LocalCache.sentencesBox, childId, [
        for (final sentence in list) sentence.toMap(),
      ]),
    );
  }

  /// Les plus utilisées d'abord, puis les plus récentes.
  static int byUse(Sentence a, Sentence b) {
    final byCount = b.useCount.compareTo(a.useCount);
    if (byCount != 0) return byCount;
    return (b.lastUsed ?? DateTime(0)).compareTo(a.lastUsed ?? DateTime(0));
  }

  /// La phrase vient d'être lue : +1 utilisation (elle est créée la
  /// première fois). [known] : la version déjà connue, pour garder ses
  /// favoris et son compteur.
  Future<Sentence> recordUse(
    String childId,
    Sentence sentence, {
    Sentence? known,
  }) async {
    final updated = sentence.copyWith(
      useCount: (known?.useCount ?? sentence.useCount) + 1,
      favorite: known?.favorite ?? sentence.favorite,
      fromParent: known?.fromParent ?? sentence.fromParent,
      lastUsed: DateTime.now(),
    );
    await _save(childId, updated);
    return updated;
  }

  /// Ajoute la phrase aux favoris de l'enfant, ou l'en retire.
  Future<void> setFavorite(String childId, Sentence sentence, bool favorite) {
    return _save(childId, sentence.copyWith(favorite: favorite));
  }

  /// Phrase préparée par le parent : toujours dans les favoris.
  Future<void> saveParentSentence(String childId, Sentence sentence) {
    return _save(childId, sentence.copyWith(favorite: true, fromParent: true));
  }

  Future<void> deleteSentence(String childId, Sentence sentence) {
    return _sync.write([
      WriteOp.delete(_sentences(childId).doc(sentence.id).path),
    ]);
  }

  Future<void> _save(String childId, Sentence sentence) {
    return _sync.write([
      WriteOp.set(_sentences(childId).doc(sentence.id).path, sentence.toMap()),
    ]);
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final sentenceRepositoryProvider = Provider<SentenceRepository?>((ref) {
  // Pour un co-parent : chez le parent qui a créé la fiche de l'enfant.
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return SentenceRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les phrases de l'enfant actif, les plus utilisées d'abord.
final sentencesProvider = StreamProvider<List<Sentence>>((ref) {
  final repository = ref.watch(sentenceRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchSentences(childId);
});
