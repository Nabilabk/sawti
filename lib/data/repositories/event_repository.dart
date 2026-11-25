import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../models/agenda_event.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import 'progress_repository.dart';

/// L'agenda d'un enfant, dans
/// `parents/{parentId}/children/{childId}/events`.
///
/// Les écritures passent par [SyncService] : un événement ajouté sans
/// Internet est envoyé au retour du réseau (et Firestore garde sa copie
/// locale pour l'affichage hors ligne).
class EventRepository {
  EventRepository(this._firestore, this.parentId, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final SyncService _sync;

  /// Les événements passés depuis plus longtemps ne sont plus chargés.
  static const Duration history = Duration(days: 31);

  CollectionReference<Map<String, dynamic>> _events(String childId) {
    return _firestore
        .collection('parents')
        .doc(parentId)
        .collection('children')
        .doc(childId)
        .collection('events');
  }

  /// Les événements de l'enfant depuis un mois, du plus proche au plus
  /// lointain.
  Stream<List<AgendaEvent>> watchEvents(String childId, {DateTime? now}) {
    final from = (now ?? DateTime.now()).subtract(history);
    return _events(childId)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
        .orderBy('date')
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              AgendaEvent.fromMap(doc.id, doc.data()),
          ],
        );
  }

  /// Crée l'événement si son id est vide, sinon le remplace.
  Future<void> saveEvent(String childId, AgendaEvent event) {
    final collection = _events(childId);
    final doc = event.id.isEmpty ? collection.doc() : collection.doc(event.id);
    return _sync.write([WriteOp.set(doc.path, event.toMap())]);
  }

  Future<void> deleteEvent(String childId, String eventId) {
    return _sync.write([WriteOp.delete(_events(childId).doc(eventId).path)]);
  }
}

/// Le dépôt de l'enfant actif (chez le parent qui a créé sa fiche), ou
/// `null` si personne n'est connecté.
final eventRepositoryProvider = Provider<EventRepository?>((ref) {
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return EventRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(syncServiceProvider),
  );
});

/// L'agenda de l'enfant actif (liste vide sans enfant actif).
final eventsProvider = StreamProvider<List<AgendaEvent>>((ref) {
  final repository = ref.watch(eventRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchEvents(childId);
});

/// L'agenda d'un enfant précis (pour planifier les rappels de chaque
/// enfant, pas seulement de l'enfant actif).
final childEventsProvider = StreamProvider.family<List<AgendaEvent>, ChildKey>((
  ref,
  key,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return EventRepository(
    FirebaseFirestore.instance,
    key.parentId.isEmpty ? user.uid : key.parentId,
    ref.watch(syncServiceProvider),
  ).watchEvents(key.childId);
});
