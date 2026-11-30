import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/note.dart';
import '../sync/sync_service.dart';
import 'progress_repository.dart';
import '../../core/constants/collections.dart';

/// Qui écrit : l'utilisateur connecté (parent ou thérapeute).
typedef NoteAuthor = ({String uid, String name, String role});

/// Les notes de séance d'un enfant, dans
/// `parents/{parentId}/children/{childId}/notes/{id}`.
///
/// Comme les autres données : copie dans le cache Hive (clé = id de
/// l'enfant) et écritures via [SyncService] (marche sans Internet).
class NotesRepository {
  NotesRepository(
    this._firestore,
    this.parentId,
    this._cache,
    this._sync,
    this.author,
  );

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;
  final NoteAuthor author;

  CollectionReference<Map<String, dynamic>> _notes(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.notes);
  }

  /// Nombre de notes lues à la fois (pagination).
  static const int pageSize = 30;

  /// Les [pageSize] notes les plus récentes de l'enfant, de la plus
  /// récente à la plus ancienne : d'abord celles du cache Hive, puis celles
  /// de Firestore. Les plus anciennes se chargent avec [fetchOlder].
  Stream<List<Note>> watchNotes(String childId) {
    return cacheThenRemote(
      cached: _cache.read<Note>(LocalCache.notesBox, childId),
      remote: _notes(childId)
          .orderBy('date', descending: true)
          .limit(pageSize)
          .snapshots()
          .map(
            (snapshot) => (
              items: snapshot.docs
                  .map((doc) => Note.fromMap(doc.id, doc.data()))
                  .toList(),
              fromCache: snapshot.metadata.isFromCache,
            ),
          ),
      save: (list) => _cache.write(LocalCache.notesBox, childId, list),
    );
  }

  /// Les [pageSize] notes écrites avant [last] (la plus ancienne déjà
  /// affichée) : `startAfterDocument`, pour ne lire que la page suivante.
  Future<List<Note>> fetchOlder(String childId, Note last) async {
    final ref = _notes(childId).doc(last.id);
    DocumentSnapshot<Map<String, dynamic>> cursor;
    try {
      cursor = await ref.get(const GetOptions(source: Source.cache));
    } on FirebaseException {
      cursor = await ref.get();
    }
    if (!cursor.exists) return const [];
    final snapshot = await _notes(childId)
        .orderBy('date', descending: true)
        .startAfterDocument(cursor)
        .limit(pageSize)
        .get();
    return [for (final doc in snapshot.docs) Note.fromMap(doc.id, doc.data())];
  }

  /// Écrit une nouvelle note, ou une réponse à la note [replyTo].
  Future<Note> add(String childId, String text, {String replyTo = ''}) async {
    final doc = _notes(childId).doc();
    final note = Note(
      id: doc.id,
      authorId: author.uid,
      authorName: author.name,
      role: author.role,
      text: text.trim(),
      date: DateTime.now(),
      replyTo: replyTo,
      readBy: [author.uid],
    );
    await _sync.write([WriteOp.set(doc.path, note.toMap())]);
    return note;
  }

  /// Modifie le texte de sa propre note.
  Future<void> edit(String childId, Note note, String text) {
    _checkOwner(note);
    final edited = note.copyWith(text: text.trim(), editedAt: DateTime.now());
    return _sync.write([
      WriteOp.set(_notes(childId).doc(note.id).path, edited.toMap()),
    ]);
  }

  /// Supprime sa propre note.
  Future<void> delete(String childId, Note note) {
    _checkOwner(note);
    return _sync.write([WriteOp.delete(_notes(childId).doc(note.id).path)]);
  }

  /// Ajoute l'utilisateur à `luPar` des notes qu'il n'a pas encore lues.
  Future<void> markRead(String childId, Iterable<Note> notes) async {
    final ops = [
      for (final note in notes)
        if (note.isUnreadFor(author.uid))
          WriteOp.update(_notes(childId).doc(note.id).path, {
            'luPar': [...note.readBy, author.uid],
          }),
    ];
    if (ops.isNotEmpty) await _sync.write(ops);
  }

  void _checkOwner(Note note) {
    if (note.authorId != author.uid) {
      throw StateError('Seul l’auteur peut modifier ou supprimer sa note.');
    }
  }
}

/// Le nom et le rôle de l'utilisateur connecté, pour signer ses notes.
final noteAuthorProvider = Provider<NoteAuthor?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  final profile = ref.watch(currentParentProvider).value;
  final role = ref.watch(userRoleProvider).value;
  return (
    uid: user.uid,
    name: profile?.name ?? user.email ?? '',
    role: role == UserRole.therapist ? noteRoleTherapist : noteRoleParent,
  );
});

/// Le dépôt des notes d'un enfant de [ChildKey.parentId] (vide = le parent
/// connecté), ou `null` si personne n'est connecté.
final notesRepositoryProvider = Provider.family<NotesRepository?, String>((
  ref,
  parentId,
) {
  final author = ref.watch(noteAuthorProvider);
  if (author == null) return null;
  return NotesRepository(
    FirebaseFirestore.instance,
    parentId.isEmpty ? author.uid : parentId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
    author,
  );
});

/// Les notes d'un enfant précis (parent ou thérapeute connecté).
final childNotesProvider = StreamProvider.family<List<Note>, ChildKey>((
  ref,
  key,
) {
  final repository = ref.watch(notesRepositoryProvider(key.parentId));
  if (repository == null) return Stream.value(const []);
  return repository.watchNotes(key.childId);
});

/// Nombre de notes que l'utilisateur connecté n'a pas encore lues (pour la
/// pastille « nouvelle note » de la fiche enfant).
final unreadNotesCountProvider = Provider.family<int, ChildKey>((ref, key) {
  final uid = ref.watch(authStateProvider).value?.uid;
  if (uid == null) return 0;
  final notes = ref.watch(childNotesProvider(key)).value ?? const [];
  return notes.where((note) => note.isUnreadFor(uid)).length;
});
