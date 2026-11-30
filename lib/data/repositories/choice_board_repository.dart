import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/local_cache.dart';
import '../models/choice_board.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import '../../core/constants/collections.dart';

/// Les tableaux « Je choisis » d'un enfant (`choiceBoards`) et
/// l'historique de ses choix (`choices`).
///
/// Même stratégie hors ligne que le reste : copie dans le cache Hive (des
/// listes de `Map`) et écritures via [SyncService] : un choix fait sans
/// Internet est envoyé au retour de la connexion.
class ChoiceBoardRepository {
  ChoiceBoardRepository(
    this._firestore,
    this.parentId,
    this._cache,
    this._sync,
  );

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  /// Nombre de choix gardés dans l'historique affiché.
  static const int historyLimit = 200;

  DocumentReference<Map<String, dynamic>> _child(String childId) => _firestore
      .collection(Collections.parents)
      .doc(parentId)
      .collection(Collections.children)
      .doc(childId);

  /// Clé du cache de l'historique (les tableaux sont sous l'id de l'enfant).
  static String historyKey(String childId) => '$childId|choix';

  List<Map<dynamic, dynamic>> _cached(String key) =>
      _cache.read<Map<dynamic, dynamic>>(LocalCache.choiceBoardsBox, key);

  /// Les tableaux, du plus récent au plus ancien.
  Stream<List<ChoiceBoard>> watchBoards(String childId) {
    return cacheThenRemote(
      cached: [
        for (final map in _cached(childId))
          ChoiceBoard.fromMap(map['id'] as String? ?? '', map),
      ],
      remote: _child(childId)
          .collection(Collections.choiceBoards)
          .snapshots()
          .map((snapshot) {
            final list =
                snapshot.docs
                    .map((doc) => ChoiceBoard.fromMap(doc.id, doc.data()))
                    .toList()
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return (items: list, fromCache: snapshot.metadata.isFromCache);
          }),
      save: (list) => _cache.write(LocalCache.choiceBoardsBox, childId, [
        for (final board in list) {...board.toMap(), 'id': board.id},
      ]),
    );
  }

  /// L'historique des choix, du plus récent au plus ancien.
  Stream<List<ChoiceRecord>> watchHistory(String childId) {
    final key = historyKey(childId);
    return cacheThenRemote(
      cached: [
        for (final map in _cached(key))
          ChoiceRecord.fromMap(map['id'] as String? ?? '', map),
      ],
      remote: _child(childId)
          .collection(Collections.choices)
          .orderBy('date', descending: true)
          .limit(historyLimit)
          .snapshots()
          .map(
            (snapshot) => (
              items: snapshot.docs
                  .map((doc) => ChoiceRecord.fromMap(doc.id, doc.data()))
                  .toList(),
              fromCache: snapshot.metadata.isFromCache,
            ),
          ),
      save: (list) => _cache.write(LocalCache.choiceBoardsBox, key, [
        for (final choice in list) {...choice.toMap(), 'id': choice.id},
      ]),
    );
  }

  /// Crée le tableau si son id est vide, sinon le remplace.
  Future<void> saveBoard(String childId, ChoiceBoard board) {
    final collection = _child(childId).collection(Collections.choiceBoards);
    final doc = board.id.isEmpty ? collection.doc() : collection.doc(board.id);
    return _sync.write([WriteOp.set(doc.path, board.toMap())]);
  }

  Future<void> deleteBoard(String childId, String boardId) {
    return _sync.write([
      WriteOp.delete(
        _child(childId).collection(Collections.choiceBoards).doc(boardId).path,
      ),
    ]);
  }

  /// L'enfant a choisi [pictogramId] dans [boardId].
  Future<void> recordChoice(
    String childId,
    String boardId,
    String pictogramId,
  ) {
    final doc = _child(childId).collection(Collections.choices).doc();
    final choice = ChoiceRecord(
      id: doc.id,
      boardId: boardId,
      pictogramId: pictogramId,
      date: DateTime.now(),
    );
    return _sync.write([WriteOp.set(doc.path, choice.toMap())]);
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final choiceBoardRepositoryProvider = Provider<ChoiceBoardRepository?>((ref) {
  // Pour un co-parent : chez le parent qui a créé la fiche de l'enfant.
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return ChoiceBoardRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les tableaux « Je choisis » de l'enfant actif.
final choiceBoardsProvider = StreamProvider<List<ChoiceBoard>>((ref) {
  final repository = ref.watch(choiceBoardRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchBoards(childId);
});

/// L'historique des choix de l'enfant actif.
final choiceHistoryProvider = StreamProvider<List<ChoiceRecord>>((ref) {
  final repository = ref.watch(choiceBoardRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchHistory(childId);
});
