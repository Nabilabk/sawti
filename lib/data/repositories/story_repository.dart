import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../local/local_cache.dart';
import '../models/story.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Une histoire trop lourde pour un document Firestore (1 Mo au plus).
class StoryTooLargeException implements Exception {
  const StoryTooLargeException(this.bytes);

  final int bytes;

  @override
  String toString() => 'Histoire trop lourde : $bytes octets.';
}

/// Les histoires sociales d'un enfant, dans
/// `parents/{parentId}/children/{childId}/stories`.
///
/// Même stratégie hors ligne que les routines : copie dans le cache Hive
/// (clé = id de l'enfant) et écritures via [SyncService].
class StoryRepository {
  StoryRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  /// Taille maximale d'une histoire enregistrée. Les photos et les voix
  /// sont rangées dans le document, et Firestore refuse un document de
  /// plus de 1 Mo : on garde de la marge.
  static const int maxStoryBytes = SizeLimits.storyBytes;

  /// Taille maximale de la voix d'une page (comme pour les pictogrammes).
  static const int maxVoiceBytes = SizeLimits.voiceBytes;

  CollectionReference<Map<String, dynamic>> _stories(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.stories);
  }

  /// Les histoires de l'enfant, de la plus récente à la plus ancienne :
  /// d'abord celles du cache Hive, puis celles de Firestore.
  Stream<List<Story>> watchStories(String childId) {
    return cacheThenRemote(
      cached: _cache.read<Story>(LocalCache.storiesBox, childId),
      remote: _stories(childId).snapshots().map((snapshot) {
        final list =
            snapshot.docs
                .map((doc) => Story.fromMap(doc.id, doc.data()))
                .toList()
              ..sort((a, b) => b.creeLe.compareTo(a.creeLe));
        return (items: list, fromCache: snapshot.metadata.isFromCache);
      }),
      save: (list) => _cache.write(LocalCache.storiesBox, childId, list),
    );
  }

  /// Taille approximative de l'histoire une fois enregistrée, en octets.
  static int sizeOf(Story story) {
    final map = story.toMap()..remove('creeLe');
    return utf8.encode(jsonEncode(map)).length;
  }

  /// Crée l'histoire si son id est vide, sinon la remplace. Renvoie l'id.
  /// Lève une [StoryTooLargeException] si elle dépasse [maxStoryBytes].
  Future<String> saveStory(String childId, Story story) async {
    final size = sizeOf(story);
    if (size > maxStoryBytes) throw StoryTooLargeException(size);
    final collection = _stories(childId);
    final doc = story.id.isEmpty ? collection.doc() : collection.doc(story.id);
    await _sync.write([WriteOp.set(doc.path, story.toMap())]);
    return doc.id;
  }

  /// Enregistre la voix du parent sur la page [pageIndex] de [story].
  /// Lève une [ArgumentError] si le son dépasse [maxVoiceBytes].
  Future<void> setPageVoice({
    required String childId,
    required Story story,
    required int pageIndex,
    required Uint8List audio,
    String mimeType = 'audio/mp4',
  }) async {
    if (audio.length > maxVoiceBytes) {
      throw ArgumentError('Voix trop lourde : ${audio.length} octets.');
    }
    await _replacePage(
      childId,
      story,
      pageIndex,
      story.pages[pageIndex].copyWith(
        audioUrl: 'data:$mimeType;base64,${base64Encode(audio)}',
      ),
    );
  }

  /// Retire la voix du parent : la phrase est de nouveau lue par la
  /// synthèse vocale.
  Future<void> removePageVoice(String childId, Story story, int pageIndex) {
    return _replacePage(
      childId,
      story,
      pageIndex,
      story.pages[pageIndex].copyWith(audioUrl: ''),
    );
  }

  Future<void> _replacePage(
    String childId,
    Story story,
    int pageIndex,
    StoryPage page,
  ) async {
    final pages = [...story.pages]..[pageIndex] = page;
    await saveStory(childId, story.copyWith(pages: pages));
  }

  Future<void> deleteStory(String childId, String storyId) {
    return _sync.write([WriteOp.delete(_stories(childId).doc(storyId).path)]);
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final storyRepositoryProvider = Provider<StoryRepository?>((ref) {
  // Pour un co-parent : chez le parent qui a créé la fiche de l'enfant.
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return StoryRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les histoires de l'enfant actif (liste vide s'il n'y en a pas).
final storiesProvider = StreamProvider<List<Story>>((ref) {
  final repository = ref.watch(storyRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchStories(childId);
});
