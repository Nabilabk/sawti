import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/drawing.dart';
import '../models/progress.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import 'progress_repository.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Les dessins d'un enfant, dans
/// `parents/{parentId}/children/{childId}/drawings`.
///
/// « D'abord sur le téléphone, puis en ligne » : l'écriture passe par
/// [SyncService] (rangée dans Hive, envoyée dès qu'Internet est là), et une
/// copie de la galerie est gardée dans le cache Hive (clé = id de
/// l'enfant).
class DrawingRepository {
  DrawingRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  /// Taille maximale d'une image. Un document Firestore ne dépasse pas
  /// 1 Mo, et le texte base64 est un tiers plus long que l'image.
  static const int maxImageBytes = SizeLimits.drawingBytes;

  /// Les dessins plus anciens ne sont pas chargés dans la galerie.
  static const int galleryLimit = 60;

  /// Dessins gardés dans le cache Hive (pour la galerie hors ligne).
  static const int cachedLimit = 24;

  CollectionReference<Map<String, dynamic>> _drawings(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.drawings);
  }

  /// Les dessins de l'enfant, du plus récent au plus ancien.
  Stream<List<Drawing>> watchDrawings(String childId) {
    return cacheThenRemote(
      cached: [
        for (final map in _cache.read<Map<dynamic, dynamic>>(
          LocalCache.drawingsBox,
          childId,
        ))
          Drawing.fromMap('${map['id'] ?? ''}', map),
      ],
      remote: _drawings(childId)
          .orderBy('creeLe', descending: true)
          .limit(galleryLimit)
          .snapshots()
          .map(
            (snapshot) => (
              items: [
                for (final doc in snapshot.docs)
                  Drawing.fromMap(doc.id, doc.data()),
              ],
              fromCache: snapshot.metadata.isFromCache,
            ),
          ),
      // Hive garde toute la boîte en mémoire : seulement les plus récents.
      save: (list) => _cache.write(LocalCache.drawingsBox, childId, [
        for (final drawing in list.take(cachedLimit))
          {...drawing.toMap(), 'id': drawing.id},
      ]),
    );
  }

  /// Enregistre le dessin ([bytes] : PNG ou JPEG déjà réduit) avec ce que
  /// l'enfant a choisi ([details]) et donne 1 étoile à l'enfant (activité
  /// `dessin`). Lève une [ArgumentError] si l'image dépasse
  /// [maxImageBytes].
  Future<Drawing> save({
    required String childId,
    required Uint8List bytes,
    required String mimeType,
    required String kind,
    String page = '',
    DrawingDetails details = const DrawingDetails(),
  }) async {
    if (bytes.length > maxImageBytes) {
      throw ArgumentError('Dessin trop lourd : ${bytes.length} octets.');
    }
    final doc = _drawings(childId).doc();
    final drawing = Drawing(
      id: doc.id,
      image: 'data:$mimeType;base64,${base64Encode(bytes)}',
      kind: kind,
      page: page,
      createdAt: DateTime.now(),
      frame: details.frame,
      pictogramIds: details.pictogramIds,
      textFr: details.textFr,
      textAr: details.textAr,
      shown: details.shown,
      durationSeconds: details.durationSeconds,
      colorCount: details.colorCount,
      stampCount: details.stampCount,
    );
    await _sync.write([WriteOp.set(doc.path, drawing.toMap())]);
    await ProgressRepository(_firestore, parentId, _cache, _sync).record(
      childId: childId,
      type: progressTypeDrawing,
      name: page.isEmpty ? kind : '$kind:$page',
      stars: 1,
      duration: Duration(seconds: details.durationSeconds),
    );
    return drawing;
  }

  /// L'enfant met (ou retire) une étoile sur son dessin.
  Future<void> setFavorite(String childId, String drawingId, bool favorite) {
    return _sync.write([
      WriteOp.update(_drawings(childId).doc(drawingId).path, {
        'favori': favorite,
      }),
    ]);
  }

  /// L'enfant enlève son dessin du frigo ([onFridge] faux), ou le parent
  /// l'y remet. Le dessin n'est jamais supprimé ainsi.
  Future<void> setOnFridge(String childId, String drawingId, bool onFridge) {
    return _sync.write([
      WriteOp.update(_drawings(childId).doc(drawingId).path, {
        'horsFrigo': !onFridge,
      }),
    ]);
  }

  /// Le parent réagit : [reaction] (une de [Drawing.reactions], ou vide
  /// pour retirer) et, s'il veut, un mot avec sa voix ([voice] :
  /// `data:audio/...`, vide pour garder celle d'avant).
  Future<void> setReaction(
    String childId,
    String drawingId, {
    String? reaction,
    String? voice,
  }) {
    return _sync.write([
      WriteOp.update(_drawings(childId).doc(drawingId).path, {
        'reaction': ?reaction,
        'reactionVoix': ?voice,
      }),
    ]);
  }

  DocumentReference<Map<String, dynamic>> _settings(String childId) =>
      _drawings(childId).parent!.collection(Collections.settings).doc('dessin');

  /// L'idée du jour choisie par le parent (id d'un pictogramme), ou vide.
  Stream<String> watchIdea(String childId) {
    return _settings(childId)
        .snapshots()
        .map((snapshot) => snapshot.data()?['idee'] as String? ?? '');
  }

  /// Le parent choisit l'idée du jour (vide : l'app en propose une).
  Future<void> setIdea(String childId, String pictogramId) {
    return _sync.write([
      WriteOp.set(_settings(childId).path, {'idee': pictogramId}),
    ]);
  }

  Future<void> delete(String childId, String drawingId) {
    return _sync.write([
      WriteOp.delete(_drawings(childId).doc(drawingId).path),
    ]);
  }
}

/// Le dépôt de l'enfant actif (chez le parent qui a créé sa fiche), ou
/// `null` si personne n'est connecté.
final drawingRepositoryProvider = Provider<DrawingRepository?>((ref) {
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return DrawingRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les dessins de l'enfant actif (galerie « Mes dessins » et parent).
final drawingsProvider = StreamProvider<List<Drawing>>((ref) {
  final repository = ref.watch(drawingRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchDrawings(childId);
});

/// L'idée du jour choisie par le parent pour l'enfant actif (vide sinon).
final drawingIdeaProvider = StreamProvider<String>((ref) {
  final repository = ref.watch(drawingRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value('');
  return repository.watchIdea(childId);
});

/// Les dessins d'un enfant précis (galerie du thérapeute).
final childDrawingsProvider = StreamProvider.family<List<Drawing>, ChildKey>((
  ref,
  key,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return DrawingRepository(
    FirebaseFirestore.instance,
    key.parentId.isEmpty ? user.uid : key.parentId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  ).watchDrawings(key.childId);
});
