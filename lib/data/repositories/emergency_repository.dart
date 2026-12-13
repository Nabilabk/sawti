import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/collections.dart';
import '../../features/settings/settings_provider.dart';
import '../models/emergency_card.dart';
import 'child_repository.dart';

/// Résultat d'un enregistrement de la fiche.
enum EmergencySaveResult {
  /// Reçue par le serveur.
  sent,

  /// Pas de réponse du serveur (pas d'Internet) : gardée sur l'appareil,
  /// Firestore l'enverra tout seul au retour d'Internet.
  pending,
}

/// La fiche d'urgence d'un enfant, dans
/// `parents/{parentId}/children/{childId}/urgence/fiche`.
///
/// Une copie est aussi gardée sur l'appareil ([EmergencyLocalStore]) : la
/// carte de l'enfant s'affiche tout de suite après l'enregistrement, et
/// même sans Internet. C'est une donnée d'urgence : elle doit toujours
/// être là.
class EmergencyRepository {
  EmergencyRepository(this._firestore, this.parentId);

  final FirebaseFirestore _firestore;
  final String parentId;

  /// Temps d'attente de la réponse du serveur avant de dire « en attente ».
  static const Duration serverTimeout = Duration(seconds: 8);

  String _path(String childId) =>
      '${Collections.childPath(parentId, childId)}/${Collections.emergency}/fiche';

  Stream<EmergencyCard> watch(String childId) {
    return _firestore
        .doc(_path(childId))
        .snapshots()
        .map((snapshot) => EmergencyCard.fromMap(snapshot.data()));
  }

  /// Envoie la fiche et attend la réponse du serveur. Une écriture refusée
  /// (règles, compte déconnecté) lève une [FirebaseException] : l'écran
  /// le dit au parent, au lieu de faire croire qu'elle est enregistrée.
  Future<EmergencySaveResult> save(String childId, EmergencyCard card) async {
    try {
      await _firestore
          .doc(_path(childId))
          .set(card.toMap())
          .timeout(serverTimeout);
      return EmergencySaveResult.sent;
    } on TimeoutException {
      return EmergencySaveResult.pending;
    }
  }
}

/// La copie de la fiche sur l'appareil (préférences), par enfant.
class EmergencyLocalStore {
  EmergencyLocalStore(this._prefs);

  final SharedPreferences? _prefs;

  static String _key(String childId) => 'emergency_card_$childId';

  EmergencyCard? read(String childId) {
    final raw = _prefs?.getString(_key(childId));
    if (raw == null) return null;
    try {
      return EmergencyCard.fromMap(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      return null;
    }
  }

  Future<void> write(String childId, EmergencyCard card) async {
    await _prefs?.setString(_key(childId), jsonEncode(card.toMap()));
  }
}

/// Le dépôt de l'enfant actif (chez le parent qui a créé sa fiche).
final emergencyRepositoryProvider = Provider<EmergencyRepository?>((ref) {
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return EmergencyRepository(FirebaseFirestore.instance, ownerId);
});

final emergencyLocalStoreProvider = Provider<EmergencyLocalStore>((ref) {
  try {
    return EmergencyLocalStore(ref.watch(sharedPreferencesProvider));
  } on Object {
    // Pas de préférences (tests) : pas de copie locale.
    return EmergencyLocalStore(null);
  }
});

/// Enregistre la fiche : d'abord sur l'appareil (la carte de l'enfant est
/// à jour tout de suite), puis sur le serveur.
Future<EmergencySaveResult> saveEmergencyCard(
  WidgetRef ref,
  String childId,
  EmergencyCard card,
) async {
  final stamped = card.copyWith(updatedAt: DateTime.now());
  await ref.read(emergencyLocalStoreProvider).write(childId, stamped);
  ref.invalidate(emergencyCardProvider(childId));
  final repository = ref.read(emergencyRepositoryProvider);
  if (repository == null) return EmergencySaveResult.pending;
  return repository.save(childId, stamped);
}

/// La fiche d'urgence de l'enfant [childId] : la copie de l'appareil tout
/// de suite, puis celle du serveur si elle est plus récente.
final emergencyCardProvider = StreamProvider.family<EmergencyCard, String>((
  ref,
  childId,
) async* {
  final local = ref.watch(emergencyLocalStoreProvider);
  var current = local.read(childId);
  yield current ?? const EmergencyCard();

  final repository = ref.watch(emergencyRepositoryProvider);
  if (repository == null) return;
  try {
    await for (final remote in repository.watch(childId)) {
      final remoteTime = remote.updatedAt;
      final localTime = current?.updatedAt;
      final newer =
          remoteTime != null &&
          (localTime == null || !remoteTime.isBefore(localTime));
      if (newer) {
        current = remote;
        await local.write(childId, remote);
        yield remote;
      }
    }
  } on Object {
    // Serveur injoignable ou refus : la copie de l'appareil reste affichée.
  }
});
