import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/local_cache.dart';
import '../models/pictogram_category.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import '../../core/constants/collections.dart';

/// Les catégories créées par le parent pour un enfant. Même stratégie hors
/// ligne que le reste : copie dans le cache Hive (une liste de `Map`) et
/// écritures via [SyncService].
class CategoryRepository {
  CategoryRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  CollectionReference<Map<String, dynamic>> _categories(String childId) =>
      _firestore
          .collection(Collections.parents)
          .doc(parentId)
          .collection(Collections.children)
          .doc(childId)
          .collection(Collections.categories);

  /// Les catégories de l'enfant, de la plus ancienne à la plus récente.
  Stream<List<PictogramCategory>> watch(String childId) {
    return cacheThenRemote(
      cached: [
        for (final map in _cache.read<Map<dynamic, dynamic>>(
          LocalCache.categoriesBox,
          childId,
        ))
          PictogramCategory.fromMap(map['id'] as String? ?? '', map),
      ],
      remote: _categories(childId).snapshots().map((snapshot) {
        final list =
            snapshot.docs
                .map((doc) => PictogramCategory.fromMap(doc.id, doc.data()))
                .toList()
              ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return (items: list, fromCache: snapshot.metadata.isFromCache);
      }),
      save: (list) => _cache.write(LocalCache.categoriesBox, childId, [
        for (final c in list) {...c.toMap(), 'id': c.id},
      ]),
    );
  }

  /// Crée la catégorie si son id est vide, sinon la remplace. Renvoie l'id.
  /// Lève une [ArgumentError] si elle n'a pas ses 4 pictogrammes.
  Future<String> save(String childId, PictogramCategory category) async {
    if (!category.isValid) {
      throw ArgumentError('Catégorie incomplète : ${category.labelFr}');
    }
    final collection = _categories(childId);
    final doc = category.id.isEmpty
        ? collection.doc()
        : collection.doc(category.id);
    await _sync.write([WriteOp.set(doc.path, category.toMap())]);
    return doc.id;
  }

  /// Supprime la catégorie ; ses pictogrammes ne sont pas supprimés.
  Future<void> delete(String childId, String categoryId) {
    return _sync.write([
      WriteOp.delete(_categories(childId).doc(categoryId).path),
    ]);
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final categoryRepositoryProvider = Provider<CategoryRepository?>((ref) {
  // Pour un co-parent : chez le parent qui a créé la fiche de l'enfant.
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return CategoryRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les catégories créées pour l'enfant actif.
final categoriesProvider = StreamProvider<List<PictogramCategory>>((ref) {
  final repository = ref.watch(categoryRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watch(childId);
});
