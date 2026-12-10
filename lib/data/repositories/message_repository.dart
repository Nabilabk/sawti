import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/collections.dart';
import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/pictogram.dart';
import '../models/visual_message.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import 'notes_repository.dart';
import 'progress_repository.dart';

/// Les messages en images d'un enfant, dans
/// `parents/{parentId}/children/{childId}/messages`.
///
/// Le parent (ou le thérapeute) écrit, l'appareil de l'enfant écoute en
/// temps réel. Sans Internet, l'envoi attend dans [SyncService].
class MessageRepository {
  MessageRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  /// Messages montrés dans l'historique du parent.
  static const int historyLimit = 60;

  CollectionReference<Map<String, dynamic>> _messages(String childId) =>
      _firestore.collection(
        '${Collections.childPath(parentId, childId)}/${Collections.messages}',
      );

  /// Les messages envoyés, du plus récent au plus ancien.
  Stream<List<VisualMessage>> watchMessages(String childId) {
    return cacheThenRemote(
      cached: [
        for (final map in _cache.read<Map<dynamic, dynamic>>(
          LocalCache.messagesBox,
          childId,
        ))
          VisualMessage.fromMap('${map['id'] ?? ''}', map),
      ],
      remote: _messages(childId)
          .orderBy('date', descending: true)
          .limit(historyLimit)
          .snapshots()
          .map(
            (snapshot) => (
              items: [
                for (final doc in snapshot.docs)
                  VisualMessage.fromMap(doc.id, doc.data()),
              ],
              fromCache: snapshot.metadata.isFromCache,
            ),
          ),
      save: (list) => _cache.write(LocalCache.messagesBox, childId, [
        for (final message in list) message.toCache(),
      ]),
    );
  }

  /// Les messages que l'enfant n'a pas encore vus, du plus ancien au plus
  /// récent (côté enfant, en temps réel).
  Stream<List<VisualMessage>> watchUnread(String childId) {
    return _messages(childId)
        .where('lu', isEqualTo: false)
        .snapshots()
        .map((snapshot) {
          return [
            for (final doc in snapshot.docs)
              VisualMessage.fromMap(doc.id, doc.data()),
          ]..sort((a, b) => a.sentAt.compareTo(b.sentAt));
        });
  }

  /// Envoie un message de 1 à 4 [pictograms], signé par [author].
  Future<void> send({
    required String childId,
    required NoteAuthor author,
    required List<Pictogram> pictograms,
    required String textFr,
    required String textAr,
    String voice = '',
  }) {
    if (pictograms.isEmpty || pictograms.length > VisualMessage.maxPictos) {
      throw ArgumentError('Un message a de 1 à 4 pictogrammes.');
    }
    final doc = _messages(childId).doc();
    final message = VisualMessage(
      id: doc.id,
      pictos: [for (final p in pictograms) MessagePicto.of(p)],
      textFr: textFr.trim(),
      textAr: textAr.trim(),
      authorId: author.uid,
      // Sans prénom connu, l'auteur porte son e-mail : jamais montré.
      authorName: author.name.contains('@') ? '' : author.name,
      role: author.role,
      sentAt: DateTime.now(),
      voice: voice,
    );
    return _sync.write([WriteOp.set(doc.path, message.toMap())]);
  }

  /// Le message vient d'être montré à l'enfant.
  Future<void> markRead(String childId, String messageId) {
    return _update(childId, messageId, {'lu': true, 'luLe': Timestamp.now()});
  }

  /// L'enfant répond avec un pictogramme.
  Future<void> reply(String childId, String messageId, MessageReply reply) {
    return _update(childId, messageId, {
      'reponse': reply.id,
      'reponduLe': Timestamp.now(),
      'reponseVue': false,
    });
  }

  /// Le parent a vu les réponses de ces messages.
  Future<void> markRepliesSeen(
    String childId,
    Iterable<VisualMessage> messages,
  ) async {
    final ops = [
      for (final message in messages)
        if (message.hasNewReply)
          WriteOp.update(_messages(childId).doc(message.id).path, {
            'reponseVue': true,
          }),
    ];
    if (ops.isNotEmpty) await _sync.write(ops);
  }

  Future<void> delete(String childId, String messageId) {
    return _sync.write([
      WriteOp.delete(_messages(childId).doc(messageId).path),
    ]);
  }

  Future<void> _update(String childId, String id, Map<String, dynamic> data) {
    return _sync.write([WriteOp.update(_messages(childId).doc(id).path, data)]);
  }
}

/// Le dépôt des messages d'un enfant de [ChildKey.parentId] (vide : le
/// parent connecté), ou `null` si personne n'est connecté.
final messageRepositoryProvider = Provider.family<MessageRepository?, String>((
  ref,
  parentId,
) {
  final uid = ref.watch(authStateProvider.select((user) => user.value?.uid));
  if (uid == null) return null;
  return MessageRepository(
    FirebaseFirestore.instance,
    parentId.isEmpty ? uid : parentId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les messages envoyés à un enfant précis (parent ou thérapeute).
final childMessagesProvider =
    StreamProvider.family<List<VisualMessage>, ChildKey>((ref, key) {
      final repository = ref.watch(messageRepositoryProvider(key.parentId));
      if (repository == null) return Stream.value(const []);
      return repository.watchMessages(key.childId);
    });

/// L'enfant actif, pour les données rangées par [ChildKey].
final selectedChildKeyProvider = Provider<ChildKey?>((ref) {
  final ownerId = ref.watch(dataOwnerIdProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (ownerId == null || childId == null) return null;
  return (parentId: ownerId, childId: childId);
});

/// Les messages pas encore vus par l'enfant actif, en temps réel.
final unreadMessagesProvider = StreamProvider<List<VisualMessage>>((ref) {
  final key = ref.watch(selectedChildKeyProvider);
  if (key == null) return Stream.value(const []);
  final repository = ref.watch(messageRepositoryProvider(key.parentId));
  if (repository == null) return Stream.value(const []);
  return repository.watchUnread(key.childId);
});

/// Nombre de réponses de l'enfant que le parent n'a pas encore vues.
final newRepliesCountProvider = Provider.family<int, ChildKey>((ref, key) {
  final messages = ref.watch(childMessagesProvider(key)).value ?? const [];
  return messages.where((message) => message.hasNewReply).length;
});
