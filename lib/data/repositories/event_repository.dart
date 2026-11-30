import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/agenda_event.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import 'progress_repository.dart';
import '../../core/constants/collections.dart';

/// L'agenda d'un enfant, dans
/// `parents/{parentId}/children/{childId}/events`.
///
/// Les écritures passent par [SyncService] : un événement ajouté sans
/// Internet est envoyé au retour du réseau. Une copie est gardée dans le
/// cache Hive (clé = id de l'enfant), comme les routines.
class EventRepository {
  EventRepository(this._firestore, this.parentId, this._sync, this._cache);

  final FirebaseFirestore _firestore;
  final String parentId;
  final SyncService _sync;
  final LocalCache _cache;

  /// Les événements passés depuis plus longtemps ne sont plus chargés.
  static const Duration history = Duration(days: 31);

  CollectionReference<Map<String, dynamic>> _events(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.events);
  }

  /// Les événements de l'enfant depuis un mois, du plus proche au plus
  /// lointain.
  Stream<List<AgendaEvent>> watchEvents(String childId, {DateTime? now}) {
    final from = (now ?? DateTime.now()).subtract(history);
    return cacheThenRemote(
      cached: [
        for (final map in _cache.read<Map<dynamic, dynamic>>(
          LocalCache.eventsBox,
          childId,
        ))
          if (_fromCache(map) case final event?
              when !event.day.isBefore(
                DateTime(from.year, from.month, from.day),
              ))
            event,
      ],
      remote: _events(childId)
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .orderBy('date')
          .snapshots()
          .map(
            (snapshot) => (
              items: [
                for (final doc in snapshot.docs)
                  AgendaEvent.fromMap(doc.id, doc.data()),
              ],
              fromCache: snapshot.metadata.isFromCache,
            ),
          ),
      save: (list) => _cache.write(LocalCache.eventsBox, childId, [
        for (final event in list) _toCache(event),
      ]),
    );
  }

  /// Hive ne connaît pas `Timestamp` : la date est rangée en millisecondes.
  static Map<String, dynamic> _toCache(AgendaEvent event) => {
    ...event.toMap(),
    'id': event.id,
    'date': event.start.millisecondsSinceEpoch,
  };

  static AgendaEvent? _fromCache(Map<dynamic, dynamic> map) {
    final date = map['date'];
    if (date is! int) return null;
    return AgendaEvent.fromMap('${map['id'] ?? ''}', {
      ...Map<String, dynamic>.from(map),
      'date': Timestamp.fromMillisecondsSinceEpoch(date),
    });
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
    ref.watch(localCacheProvider),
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
    ref.watch(localCacheProvider),
  ).watchEvents(key.childId);
});
