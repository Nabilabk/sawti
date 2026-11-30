import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import 'child_repository.dart';
import '../../core/constants/collections.dart';

/// Un besoin de l'enfant à signaler au parent (par exemple un câlin).
class ChildAlert {
  const ChildAlert({
    required this.id,
    required this.need,
    required this.level,
    required this.date,
  });

  final String id;

  /// Id de la stratégie demandée (par exemple `calin`).
  final String need;

  /// Niveau du thermomètre au moment de la demande (4 ou 5).
  final int level;
  final DateTime date;
}

/// Les alertes d'un enfant, dans
/// `parents/{parentId}/children/{childId}/alerts/{id}` : le parent (et les
/// co-parents) les voient dans l'espace parent, sur tous leurs appareils.
class AlertRepository {
  AlertRepository(this._firestore, this.parentId);

  final FirebaseFirestore _firestore;
  final String parentId;

  CollectionReference<Map<String, dynamic>> _alerts(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.alerts);
  }

  /// Envoie une alerte. Sans Internet, Firestore la garde et l'envoie au
  /// retour du réseau (on n'attend pas la réponse).
  void send({
    required String childId,
    required String need,
    required int level,
  }) {
    unawaited(
      _alerts(childId)
          .add({
            'besoin': need,
            'niveau': level,
            'date': Timestamp.now(),
            'vu': false,
          })
          .catchError((Object error) {
            debugPrint('Alerte non envoyée : $error');
            return _alerts(childId).doc();
          }),
    );
  }

  /// Les alertes pas encore vues, de la plus ancienne à la plus récente.
  Stream<List<ChildAlert>> watchUnseen(String childId) {
    return _alerts(childId).where('vu', isEqualTo: false).snapshots().map((
      snapshot,
    ) {
      final list = [
        for (final doc in snapshot.docs)
          ChildAlert(
            id: doc.id,
            need: doc.data()['besoin'] as String? ?? '',
            level: (doc.data()['niveau'] as num?)?.toInt() ?? 0,
            date:
                (doc.data()['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
          ),
      ];
      list.sort((a, b) => a.date.compareTo(b.date));
      return list;
    });
  }

  Future<void> markSeen(String childId, String id) async {
    try {
      await _alerts(childId).doc(id).update({'vu': true});
    } catch (error) {
      debugPrint('Alerte non mise à jour : $error');
    }
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final alertRepositoryProvider = Provider<AlertRepository?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return AlertRepository(FirebaseFirestore.instance, user.uid);
});

/// Les alertes pas encore vues de l'enfant actif.
final unseenAlertsProvider = StreamProvider<List<ChildAlert>>((ref) {
  final repository = ref.watch(alertRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((c) => c?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchUnseen(childId);
});
