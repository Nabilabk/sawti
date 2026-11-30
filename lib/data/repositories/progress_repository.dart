import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/monitoring.dart';
import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/goal.dart';
import '../models/progress.dart';
import '../models/week_stats.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import 'goals_repository.dart';
import 'stats_repository.dart';
import '../../core/constants/collections.dart';

/// Un enfant précis : l'id de son parent et le sien. Le parent voit ses
/// enfants ; le thérapeute voit des enfants de plusieurs parents.
typedef ChildKey = ({String parentId, String childId});

/// Les activités terminées d'un enfant, dans
/// `parents/{parentId}/children/{childId}/progress/{id}`.
///
/// Copie dans le cache Hive (clé = id de l'enfant) et écritures via
/// [SyncService] : une partie jouée sans Internet compte quand même.
class ProgressRepository {
  ProgressRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  CollectionReference<Map<String, dynamic>> _progress(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.progress);
  }

  /// Enregistre une activité terminée : à appeler en fin de partie
  /// ([progressTypeGame]), en fin de routine ([progressTypeRoutine]) ou à
  /// la dernière page d'une histoire ([progressTypeStory]).
  ///
  /// [stars] est ramené entre 0 et 3, [score] est le nombre de bonnes
  /// réponses (sur 10 pour un jeu), [level] le niveau joué. Pour le jeu
  /// des émotions, [found] et [missed] donnent les émotions trouvées du
  /// premier coup et ratées (pour les statistiques).
  Future<Progress> record({
    required String childId,
    required String type,
    required String name,
    required int stars,
    int score = 0,
    Duration duration = Duration.zero,
    DateTime? date,
    int level = 0,
    List<String> found = const [],
    List<String> missed = const [],
  }) async {
    final doc = _progress(childId).doc();
    final progress = Progress(
      id: doc.id,
      type: type,
      name: name,
      score: score,
      stars: stars.clamp(0, 3),
      date: date ?? DateTime.now(),
      durationSeconds: duration.inSeconds,
      level: level,
      found: found,
      missed: missed,
    );
    // L'activité et l'agrégat de sa semaine (`stats/{lundi}`), lu par les
    // graphiques, partent ensemble.
    final week = weekStart(progress.date);
    await _sync.write([
      WriteOp.set(doc.path, progress.toMap()),
      WriteOp.increment(StatsRepository.docPath(parentId, childId, week), {
        'semaine': StatsRepository.weekKey(week),
        ...WeekStats.increments(progress, week),
      }),
    ]);
    if (progress.isBonus) return progress;
    if (progress.isSentence) {
      await Monitoring.phraseLue(words: score);
      return progress;
    }
    if (progress.isDrawing) return progress;
    // En arrière-plan : la fin de partie n'attend pas la lecture des
    // objectifs (qui peut être lente avec un mauvais réseau).
    unawaited(_advanceGoals(childId, progress));
    if (progress.isRoutine) {
      await Monitoring.routineTerminee(name: name, stars: progress.stars);
    } else if (progress.isStory) {
      await Monitoring.histoireLue(name: name);
    } else {
      await Monitoring.jeuTermine(
        name: name,
        score: score,
        stars: progress.stars,
      );
    }
    return progress;
  }

  /// Fait avancer les objectifs de la semaine qui correspondent à
  /// [progress] ; chaque objectif atteint donne [goalBonusStars] étoiles
  /// bonus (une activité `bonus`). Une erreur ici n'empêche jamais
  /// d'enregistrer l'activité.
  Future<void> _advanceGoals(String childId, Progress progress) async {
    try {
      final reached = await GoalsRepository(
        _firestore,
        parentId,
        _cache,
        _sync,
      ).applyProgress(childId, progress);
      for (final goal in reached) {
        await record(
          childId: childId,
          type: progressTypeBonus,
          name: '${goal.type}:${goal.target}',
          stars: goalBonusStars,
          date: progress.date,
        );
      }
    } catch (error) {
      debugPrint('Objectifs non mis à jour : $error');
    }
  }

  /// Toutes les activités de l'enfant, de la plus récente à la plus
  /// ancienne : d'abord celles du cache Hive, puis celles de Firestore.
  Stream<List<Progress>> watchAll(String childId) {
    return cacheThenRemote(
      cached: _cache.read<Progress>(LocalCache.progressBox, childId),
      remote: _progress(childId)
          .orderBy('date', descending: true)
          .snapshots()
          .map(
            (snapshot) => (
              items: snapshot.docs
                  .map((doc) => Progress.fromMap(doc.id, doc.data()))
                  .toList(),
              fromCache: snapshot.metadata.isFromCache,
            ),
          ),
      save: (list) => _cache.write(LocalCache.progressBox, childId, list),
    );
  }

  /// Nombre d'activités lues à la fois dans l'historique.
  static const int pageSize = 30;

  /// Une page de l'historique, de la plus récente à la plus ancienne :
  /// les [pageSize] activités après [after] (`startAfterDocument`), de
  /// type [type] si donné (index composite `type` + `date`).
  Future<List<Progress>> fetchPage(
    String childId, {
    Progress? after,
    String? type,
  }) async {
    Query<Map<String, dynamic>> query = _progress(childId);
    if (type != null) query = query.where('type', isEqualTo: type);
    query = query.orderBy('date', descending: true);
    if (after != null) {
      final ref = _progress(childId).doc(after.id);
      DocumentSnapshot<Map<String, dynamic>> cursor;
      try {
        cursor = await ref.get(const GetOptions(source: Source.cache));
      } on FirebaseException {
        cursor = await ref.get();
      }
      if (!cursor.exists) return const [];
      query = query.startAfterDocument(cursor);
    }
    final snapshot = await query.limit(pageSize).get();
    return [
      for (final doc in snapshot.docs) Progress.fromMap(doc.id, doc.data()),
    ];
  }

  /// Les activités de la semaine (du lundi au dimanche) qui contient
  /// [day] (aujourd'hui par défaut).
  Stream<List<Progress>> watchWeek(String childId, {DateTime? day}) {
    final start = weekStart(day ?? DateTime.now());
    final end = start.add(const Duration(days: 7));
    return watchAll(childId).map(
      (list) => list
          .where((p) => !p.date.isBefore(start) && p.date.isBefore(end))
          .toList(),
    );
  }

  /// Le total des étoiles gagnées par l'enfant depuis le début.
  Stream<int> totalStars(String childId) {
    return watchAll(childId).map(ProgressStats.sumStars);
  }
}

/// Le lundi à minuit de la semaine qui contient [day].
DateTime weekStart(DateTime day) {
  final date = DateTime(day.year, day.month, day.day);
  return date.subtract(Duration(days: date.weekday - DateTime.monday));
}

/// Les chiffres de l'écran Progrès pour une semaine.
class ProgressStats {
  ProgressStats._({
    required this.starsPerDay,
    required this.routinesDone,
    required this.gamesPlayed,
    required this.bestScoreByGame,
    required this.averageRoutineDuration,
    required this.weekActivities,
  });

  /// Calcule les chiffres de la semaine qui commence le lundi [start].
  factory ProgressStats.forWeek(List<Progress> all, DateTime start) {
    final end = start.add(const Duration(days: 7));
    final week = all
        .where((p) => !p.date.isBefore(start) && p.date.isBefore(end))
        .toList();

    final starsPerDay = List<int>.filled(7, 0);
    for (final p in week) {
      final day = DateTime(p.date.year, p.date.month, p.date.day);
      final index = day.difference(start).inDays;
      if (index >= 0 && index < 7) starsPerDay[index] += p.stars;
    }

    final routines = week.where((p) => p.isRoutine).toList();
    final games = week.where((p) => p.isGame).toList();

    final best = <String, int>{};
    for (final game in games) {
      final current = best[game.name];
      if (current == null || game.score > current) best[game.name] = game.score;
    }

    final timed = routines.where((p) => p.durationSeconds > 0).toList();
    final average = timed.isEmpty
        ? null
        : Duration(
            seconds:
                timed.fold(0, (total, p) => total + p.durationSeconds) ~/
                timed.length,
          );

    return ProgressStats._(
      starsPerDay: starsPerDay,
      routinesDone: routines.length,
      gamesPlayed: games.length,
      bestScoreByGame: best,
      averageRoutineDuration: average,
      weekActivities: week,
    );
  }

  /// Étoiles gagnées chaque jour, du lundi (0) au dimanche (6).
  final List<int> starsPerDay;
  final int routinesDone;
  final int gamesPlayed;

  /// Meilleur score de la semaine pour chaque jeu (nom du jeu → score).
  final Map<String, int> bestScoreByGame;

  /// Temps moyen d'une routine, ou `null` si aucune n'a été chronométrée.
  final Duration? averageRoutineDuration;

  /// Les activités de la semaine, de la plus récente à la plus ancienne.
  final List<Progress> weekActivities;

  int get weekStars => starsPerDay.fold(0, (total, stars) => total + stars);

  static int sumStars(List<Progress> list) =>
      list.fold(0, (total, p) => total + p.stars);

  /// Les [count] activités les plus récentes de [all].
  static List<Progress> latest(List<Progress> all, {int count = 10}) {
    final sorted = [...all]..sort((a, b) => b.date.compareTo(a.date));
    return sorted.take(count).toList();
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final progressRepositoryProvider = Provider<ProgressRepository?>((ref) {
  // Pour un co-parent : chez le parent qui a créé la fiche de l'enfant.
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return ProgressRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les activités d'un enfant précis (parent ou thérapeute connecté).
final childProgressProvider = StreamProvider.family<List<Progress>, ChildKey>((
  ref,
  key,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return ProgressRepository(
    FirebaseFirestore.instance,
    // Les enfants du parent n'ont pas `parentId` (c'est le chemin) : vide,
    // c'est un enfant du parent connecté.
    key.parentId.isEmpty ? user.uid : key.parentId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  ).watchAll(key.childId);
});

/// Les activités de l'enfant actif, de la plus récente à la plus ancienne
/// (liste vide s'il n'y a pas d'enfant actif).
final progressProvider = StreamProvider<List<Progress>>((ref) {
  final repository = ref.watch(progressRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchAll(childId);
});

/// Le total des étoiles de l'enfant actif (pour l'écran « Mes étoiles »).
final totalStarsProvider = Provider<int>((ref) {
  final list = ref.watch(progressProvider).value ?? const [];
  return ProgressStats.sumStars(list);
});
