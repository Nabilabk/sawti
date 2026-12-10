import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';
import '../../features/album/badge_rules.dart';
import '../../features/parent/auth_service.dart';
import '../../features/settings/settings_provider.dart';
import '../local/local_cache.dart';
import '../models/badge.dart';
import '../models/progress.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import 'progress_repository.dart';

/// Les badges gagnés d'un enfant, dans
/// `parents/{parentId}/children/{childId}/badges`.
class BadgeRepository {
  BadgeRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  CollectionReference<Map<String, dynamic>> _badges(String childId) =>
      _firestore.collection(
        '${Collections.childPath(parentId, childId)}/${Collections.badges}',
      );

  /// Les badges gagnés, du plus récent au plus ancien.
  Stream<List<ChildBadge>> watch(String childId) {
    return cacheThenRemote(
      cached: [
        for (final map in _cache.read<Map<dynamic, dynamic>>(
          LocalCache.badgesBox,
          childId,
        ))
          ChildBadge.fromMap('${map['id'] ?? ''}', map),
      ],
      remote: _badges(childId).snapshots().map(
        (snapshot) => (
          items: [
            for (final doc in snapshot.docs)
              ChildBadge.fromMap(doc.id, doc.data()),
          ]..sort((a, b) => b.earnedAt.compareTo(a.earnedAt)),
          fromCache: snapshot.metadata.isFromCache,
        ),
      ),
      save: (list) => _cache.write(LocalCache.badgesBox, childId, [
        for (final badge in list) {...badge.toMap(), 'id': badge.id},
      ]),
    );
  }

  /// Les ids des badges déjà en ligne, lus sur le serveur (erreur sans
  /// Internet).
  Future<Set<String>> fetchIds(String childId) async {
    final snapshot = await _badges(childId)
        .get(const GetOptions(source: Source.server))
        .timeout(Timeouts.request);
    return {for (final doc in snapshot.docs) doc.id};
  }

  /// Enregistre des badges tout juste gagnés, pas encore vus du parent.
  Future<void> unlock(String childId, List<BadgeProgress> earned) {
    return _sync.write([
      for (final progress in earned)
        if (progress.earnedAt case final date?)
          WriteOp.set(
            _badges(childId).doc(progress.badge.id).path,
            ChildBadge(id: progress.badge.id, earnedAt: date).toMap(),
          ),
    ]);
  }

  /// Le parent a vu ces badges.
  Future<void> markSeen(String childId, Iterable<ChildBadge> badges) async {
    final ops = [
      for (final badge in badges)
        if (!badge.seenByParent)
          WriteOp.update(_badges(childId).doc(badge.id).path, {
            'vuParent': true,
          }),
    ];
    if (ops.isNotEmpty) await _sync.write(ops);
  }
}

/// Les badges gagnés d'un enfant précis (statistiques, côté parent ou
/// thérapeute).
final badgesOfChildProvider = StreamProvider.family<List<ChildBadge>, ChildKey>(
  (ref, key) {
    final uid = ref.watch(authStateProvider.select((user) => user.value?.uid));
    if (uid == null) return Stream.value(const []);
    return BadgeRepository(
      FirebaseFirestore.instance,
      key.parentId.isEmpty ? uid : key.parentId,
      ref.watch(localCacheProvider),
      ref.watch(syncServiceProvider),
    ).watch(key.childId);
  },
);

/// Le dépôt de l'enfant actif (chez le parent qui a créé sa fiche).
final badgeRepositoryProvider = Provider<BadgeRepository?>((ref) {
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return BadgeRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les badges gagnés de l'enfant actif.
final childBadgesProvider = StreamProvider<List<ChildBadge>>((ref) {
  final repository = ref.watch(badgeRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watch(childId);
});

/// Les badges que le parent n'a pas encore vus.
final unseenBadgesProvider = Provider<List<ChildBadge>>((ref) {
  final badges = ref.watch(childBadgesProvider).value ?? const [];
  return [
    for (final badge in badges)
      if (!badge.seenByParent) badge,
  ];
});

/// Où en est l'enfant actif pour chaque badge. Un badge déjà enregistré
/// reste gagné, même si ses activités ne sont plus là. Vide sans enfant ou
/// avant que ses activités soient chargées.
final badgeProgressProvider = Provider<List<BadgeProgress>>((ref) {
  final child = ref.watch(selectedChildProvider);
  final List<Progress>? progress = ref.watch(progressProvider).value;
  if (child == null || progress == null) return const [];
  final stored = {
    for (final badge in ref.watch(childBadgesProvider).value ?? const [])
      badge.id: badge,
  };
  return [
    for (final p in computeBadges(
      progress: progress,
      now: DateTime.now(),
      numbers: child.counting.mastered,
      letters: child.letters.mastered,
    ))
      if (stored[p.badge.id] case final badge?)
        BadgeProgress(
          badge: p.badge,
          count: p.target,
          target: p.target,
          earnedAt: badge.earnedAt,
        )
      else
        p,
  ];
});

// ------------------------------------------------------ badges déjà fêtés

String _celebratedKey(String childId) => 'badges.celebrated.$childId';

/// Les badges déjà fêtés de l'enfant, gardés sur l'appareil. `null` tant
/// qu'on ne sait pas : sur un nouvel appareil, la liste en ligne est lue
/// une fois, sinon tous les anciens badges seraient fêtés à nouveau.
final celebratedBadgesProvider = FutureProvider.family<Set<String>?, String>((
  ref,
  childId,
) async {
  final prefs = ref.watch(sharedPreferencesProvider);
  final saved = prefs.getStringList(_celebratedKey(childId));
  if (saved != null) return saved.toSet();
  // Réessayé au retour du réseau.
  final online = ref.watch(connectivityProvider).value ?? false;
  final repository = ref.watch(badgeRepositoryProvider);
  if (!online || repository == null) return null;
  try {
    final ids = await repository.fetchIds(childId);
    await prefs.setStringList(_celebratedKey(childId), ids.toList());
    return ids;
  } catch (error) {
    debugPrint('Badges déjà gagnés inconnus : $error');
    return null;
  }
});

/// Retient sur l'appareil que ces badges ont été fêtés (même si l'envoi en
/// ligne attend Internet).
Future<void> rememberCelebrated(
  WidgetRef ref,
  String childId,
  Iterable<String> ids,
) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final saved = prefs.getStringList(_celebratedKey(childId)) ?? const [];
  await prefs.setStringList(
    _celebratedKey(childId),
    {...saved, ...ids}.toList(),
  );
  ref.invalidate(celebratedBadgesProvider(childId));
}
