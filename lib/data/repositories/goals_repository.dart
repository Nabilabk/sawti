import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/goal.dart';
import '../models/mood.dart';
import '../models/progress.dart';
import '../sync/sync_service.dart';
import 'progress_repository.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Une semaine précise d'un enfant : ses objectifs sont dans un document.
typedef GoalsKey = ({ChildKey child, DateTime week});

/// Les objectifs de la semaine d'un enfant, dans
/// `parents/{parentId}/children/{childId}/goals/{semaine}` où `semaine` est
/// le lundi au format `2026-11-16`.
///
/// Copie dans le cache Hive (clé `{childId}|{semaine}`) et écritures via
/// [SyncService], comme les autres données.
class GoalsRepository {
  GoalsRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  /// Nom du document de la semaine qui commence le lundi [week].
  static String weekKey(DateTime week) => Mood.dateKey(weekStart(week));

  DocumentReference<Map<String, dynamic>> _doc(String childId, DateTime week) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.goals)
        .doc(weekKey(week));
  }

  String _cacheKey(String childId, DateTime week) =>
      '$childId|${weekKey(week)}';

  static List<Goal> _fromData(Map<String, dynamic>? data) {
    final list = data?['objectifs'] as List<dynamic>? ?? const [];
    return [
      for (final item in list)
        if (item is Map) Goal.fromMap(Map<String, dynamic>.from(item)),
    ];
  }

  /// Les objectifs de la semaine [week] : d'abord ceux du cache Hive, puis
  /// ceux de Firestore à chaque changement.
  Stream<List<Goal>> watchWeek(String childId, DateTime week) {
    return cacheThenRemote(
      cached: _cache.read<Goal>(LocalCache.goalsBox, _cacheKey(childId, week)),
      remote: _doc(childId, week).snapshots().map(
        (snapshot) => (
          items: _fromData(snapshot.data()),
          fromCache: snapshot.metadata.isFromCache,
        ),
      ),
      save: (list) =>
          _cache.write(LocalCache.goalsBox, _cacheKey(childId, week), list),
    );
  }

  /// Remplace la liste des objectifs de la semaine [week].
  Future<void> saveWeek(String childId, DateTime week, List<Goal> goals) async {
    await _cache.write(LocalCache.goalsBox, _cacheKey(childId, week), goals);
    await _sync.write([
      WriteOp.set(_doc(childId, week).path, {
        'objectifs': [for (final goal in goals) goal.toMap()],
        'modifieLe': Timestamp.now(),
      }),
    ]);
  }

  /// Ajoute [goal] (sans id) ou remplace celui qui a le même id.
  Future<void> saveGoal(
    String childId,
    DateTime week,
    List<Goal> current,
    Goal goal,
  ) {
    final withId = goal.id.isEmpty
        ? Goal(
            id: _firestore.collection('_').doc().id,
            type: goal.type,
            target: goal.target,
            count: goal.count,
            done: goal.done,
            authorId: goal.authorId,
          )
        : goal;
    final exists = current.any((g) => g.id == withId.id);
    return saveWeek(childId, week, [
      for (final g in current) g.id == withId.id ? withId : g,
      if (!exists) withId,
    ]);
  }

  Future<void> deleteGoal(
    String childId,
    DateTime week,
    List<Goal> current,
    String goalId,
  ) {
    return saveWeek(childId, week, [
      for (final g in current)
        if (g.id != goalId) g,
    ]);
  }

  /// Fait avancer les objectifs de la semaine qui correspondent à
  /// [progress]. Renvoie ceux qui viennent d'être atteints (pour le bonus).
  ///
  /// Lit d'abord Firestore (le thérapeute a pu changer les objectifs), puis
  /// le cache Hive sans réponse : une partie jouée hors ligne compte quand
  /// même.
  Future<List<Goal>> applyProgress(String childId, Progress progress) async {
    final week = weekStart(progress.date);
    List<Goal> goals;
    try {
      final snapshot = await _doc(
        childId,
        week,
      ).get().timeout(Timeouts.quickRead);
      goals = _fromData(snapshot.data());
    } catch (error) {
      debugPrint('Objectifs lus dans le cache : $error');
      goals = _cache.read<Goal>(LocalCache.goalsBox, _cacheKey(childId, week));
    }
    if (goals.isEmpty) return const [];
    final update = applyProgressToGoals(goals, progress);
    if (update.changed) await saveWeek(childId, week, update.goals);
    return update.reached;
  }
}

/// Les objectifs d'une semaine d'un enfant précis (parent ou thérapeute).
final weekGoalsProvider = StreamProvider.family<List<Goal>, GoalsKey>((
  ref,
  key,
) {
  final repository = ref.watch(goalsRepositoryProvider(key.child.parentId));
  if (repository == null) return Stream.value(const []);
  return repository.watchWeek(key.child.childId, key.week);
});

/// Le dépôt des objectifs des enfants de [parentId] (vide = le parent
/// connecté), ou `null` si personne n'est connecté.
final goalsRepositoryProvider = Provider.family<GoalsRepository?, String>((
  ref,
  parentId,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return GoalsRepository(
    FirebaseFirestore.instance,
    parentId.isEmpty ? user.uid : parentId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});
