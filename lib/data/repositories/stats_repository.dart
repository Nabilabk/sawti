import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../models/mood.dart';
import '../models/progress.dart';
import '../models/week_stats.dart';
import '../sync/sync_service.dart';
import 'mood_repository.dart';
import 'progress_repository.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Un enfant et une période (pour les statistiques avancées).
typedef StatsKey = ({ChildKey child, StatsPeriod period});

/// Les agrégats hebdomadaires d'un enfant, dans
/// `parents/{parentId}/children/{childId}/stats/{lundi}` (voir
/// [WeekStats]). Mis à jour par `progressRepository.record()` ; les
/// graphiques lisent au plus 13 documents au lieu de toutes les activités.
///
/// Le document `stats/info` dit que les agrégats sont complets : sans lui
/// (activités enregistrées avant la semaine 4, profil importé), ils sont
/// recalculés une fois depuis les progrès par [rebuild].
class StatsRepository {
  StatsRepository(this._firestore, this.parentId, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final SyncService _sync;

  /// Version du calcul : l'augmenter force un nouveau [rebuild].
  static const int version = 1;

  static String weekKey(DateTime week) => Mood.dateKey(weekStart(week));

  static String docPath(String parentId, String childId, DateTime week) =>
      '${Collections.childPath(parentId, childId)}/${Collections.stats}/'
      '${weekKey(week)}';

  CollectionReference<Map<String, dynamic>> _stats(String childId) =>
      _firestore.collection(
        '${Collections.childPath(parentId, childId)}/${Collections.stats}',
      );

  /// `true` quand les agrégats de l'enfant sont complets.
  Stream<bool> watchReady(String childId) {
    return _stats(childId).doc('info').snapshots().map((snapshot) {
      final value = snapshot.data()?['version'];
      return value is num && value >= version;
    });
  }

  /// Les semaines [mondays] (du plus ancien au plus récent) : une seule
  /// requête sur le champ `semaine`. Une semaine sans document est vide.
  Stream<List<WeekStats>> watchWeeks(String childId, List<DateTime> mondays) {
    return _stats(childId)
        .where('semaine', isGreaterThanOrEqualTo: weekKey(mondays.first))
        .where('semaine', isLessThanOrEqualTo: weekKey(mondays.last))
        .snapshots()
        .map((snapshot) {
          final byKey = {for (final doc in snapshot.docs) doc.id: doc.data()};
          return [
            for (final monday in mondays)
              WeekStats.fromMap(monday, byKey[weekKey(monday)] ?? const {}),
          ];
        });
  }

  /// Ajoute [count] cartes imprimées à la semaine en cours. Ce n'est pas
  /// une activité de l'enfant : le chiffre n'existe que dans l'agrégat.
  Future<void> addPrintedCards(String childId, int count) {
    final week = weekStart(DateTime.now());
    return _sync.write([
      WriteOp.increment(docPath(parentId, childId, week), {
        'semaine': weekKey(week),
        'cartes': count,
      }),
    ]);
  }

  /// Recalcule tous les agrégats depuis les activités de l'enfant (lues
  /// une fois dans Firestore) et marque `stats/info`. Réservé au parent :
  /// le thérapeute ne peut pas écrire.
  Future<void> rebuild(String childId) async {
    final snapshot = await _firestore
        .collection(
          '${Collections.childPath(parentId, childId)}/${Collections.progress}',
        )
        .get()
        .timeout(Timeouts.stats);
    // Sans réponse du serveur, la liste peut être incomplète : on
    // réessaiera à la prochaine ouverture.
    if (snapshot.metadata.isFromCache) return;
    final all = [
      for (final doc in snapshot.docs) Progress.fromMap(doc.id, doc.data()),
    ];
    final mondays = {for (final p in all) weekStart(p.date)};
    // Les cartes imprimées ne viennent pas des activités : on les garde.
    final before = await _stats(childId).get().timeout(Timeouts.stats);
    final cards = {for (final doc in before.docs) doc.id: doc.data()['cartes']};
    await _sync.write([
      for (final monday in mondays)
        WriteOp.set(docPath(parentId, childId, monday), {
          ...WeekStats.fromProgress(all, monday).toMap(),
          'cartes': ?cards[weekKey(monday)],
          'semaine': weekKey(monday),
        }),
      WriteOp.set(_stats(childId).doc('info').path, {
        'version': version,
        'reconstruitLe': Timestamp.now(),
      }),
    ]);
  }
}

final statsRepositoryProvider = Provider.family<StatsRepository?, String>((
  ref,
  parentId,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return StatsRepository(
    FirebaseFirestore.instance,
    parentId.isEmpty ? user.uid : parentId,
    ref.watch(syncServiceProvider),
  );
});

/// `true` quand les agrégats de l'enfant sont complets.
final statsReadyProvider = StreamProvider.family<bool, ChildKey>((ref, key) {
  final repository = ref.watch(statsRepositoryProvider(key.parentId));
  if (repository == null) return Stream.value(false);
  return repository.watchReady(key.childId);
});

final _aggregatedWeeksProvider =
    StreamProvider.family<List<WeekStats>, StatsKey>((ref, key) {
      final repository = ref.watch(statsRepositoryProvider(key.child.parentId));
      if (repository == null) return Stream.value(const []);
      return repository.watchWeeks(
        key.child.childId,
        key.period.mondays(weekStart(DateTime.now())),
      );
    });

/// Les cartes imprimées de chaque semaine de la période (clé : le lundi),
/// ou `null` avant la réponse. Lu directement dans les agrégats, même pas
/// encore recalculés : ce chiffre ne vient pas des activités.
final printedCardsProvider = Provider.family<Map<DateTime, int>?, StatsKey>((
  ref,
  key,
) {
  final weeks = ref.watch(_aggregatedWeeksProvider(key)).value;
  if (weeks == null) return null;
  return {for (final week in weeks) week.week: week.printedCards};
});

/// Enfants déjà recalculés pendant cette session (un seul [rebuild]).
final Set<String> _rebuilt = {};

/// Les semaines de la période, de la plus ancienne à la plus récente
/// (la dernière est la semaine en cours) : lues dans les agrégats quand
/// ils sont prêts, sinon calculées depuis les progrès (et, côté parent,
/// les agrégats sont recalculés une fois).
final periodStatsProvider =
    Provider.family<AsyncValue<List<WeekStats>>, StatsKey>((ref, key) {
      final ready = ref.watch(statsReadyProvider(key.child));
      if (ready.value == true) {
        return ref.watch(_aggregatedWeeksProvider(key));
      }
      final mondays = key.period.mondays(weekStart(DateTime.now()));
      final progress = ref.watch(childProgressProvider(key.child));
      final uid = ref.watch(authStateProvider).value?.uid;
      final ownChild =
          uid != null &&
          (key.child.parentId.isEmpty || key.child.parentId == uid);
      if (ready.value == false && ownChild && _rebuilt.add(key.child.childId)) {
        final repository = ref.read(
          statsRepositoryProvider(key.child.parentId),
        );
        unawaited(
          repository?.rebuild(key.child.childId).catchError((Object error) {
            debugPrint('Agrégats non recalculés : $error');
          }),
        );
      }
      return progress.whenData(
        (all) => [
          for (final monday in mondays) WeekStats.fromProgress(all, monday),
        ],
      );
    });

/// Les humeurs d'un enfant précis (parent ou thérapeute), de la plus
/// récente à la plus ancienne.
final childMoodsProvider = StreamProvider.family<List<Mood>, ChildKey>((
  ref,
  key,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return MoodRepository(
    FirebaseFirestore.instance,
    key.parentId.isEmpty ? user.uid : key.parentId,
    ref.watch(syncServiceProvider),
  ).watchAll(key.childId);
});

/// L'humeur de chaque jour de la semaine qui commence le lundi [week]
/// (du lundi au dimanche ; `null` si l'enfant n'a pas répondu).
List<Mood?> moodsOfWeek(List<Mood> moods, DateTime week) {
  final byDate = {for (final mood in moods) mood.date: mood};
  return [
    for (var day = 0; day < 7; day++)
      byDate[Mood.dateKey(DateTime(week.year, week.month, week.day + day))],
  ];
}
