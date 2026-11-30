import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/child.dart';
import '../models/invitation.dart';
import '../models/pictogram.dart';
import '../models/routine.dart';
import '../sync/sync_service.dart';
import 'pictogram_repository.dart';
import 'progress_repository.dart';
import 'routine_repository.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Le profil d'un thérapeute, dans `therapists/{uid}`.
class TherapistProfile {
  const TherapistProfile({
    required this.uid,
    required this.name,
    required this.email,
  });

  final String uid;
  final String name;
  final String email;

  factory TherapistProfile.fromMap(String uid, Map<String, dynamic> map) {
    return TherapistProfile(
      uid: uid,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
    );
  }
}

/// Pourquoi un code n'a pas marché : `invalidCode` (pas 6 chiffres),
/// `notFound` (code inconnu ou déjà utilisé), `expired` (plus de 48 h),
/// `network` (pas d'Internet), `denied` (refusé par les règles Firestore,
/// par exemple si elles ne sont pas encore déployées).
class InvitationException implements Exception {
  const InvitationException(this.reason);

  final String reason;

  /// Clé de traduction du message à afficher.
  String get messageKey => 'therapist.error.$reason';

  @override
  String toString() => 'InvitationException($reason)';
}

/// L'accès thérapeute :
/// - côté parent : créer un code d'invitation, retirer un thérapeute ;
/// - côté thérapeute : rejoindre un enfant avec un code, voir ses enfants.
class TherapistRepository {
  TherapistRepository(this._firestore, this.uid, this._sync);

  final FirebaseFirestore _firestore;

  /// L'utilisateur connecté (parent ou thérapeute).
  final String uid;
  final SyncService _sync;

  static const Duration _timeout = Timeouts.write;

  CollectionReference<Map<String, dynamic>> get _invitations =>
      _firestore.collection(Collections.invitations);

  // ---------------------------------------------------------------- parent

  /// Crée un code à 6 chiffres valable 48 h pour [child] : pour un
  /// thérapeute, ou pour l'autre parent si [forParent]. Il faut Internet
  /// (le code doit exister sur le serveur pour être lu).
  Future<Invitation> createInvitation(
    Child child, {
    bool forParent = false,
    Random? random,
  }) async {
    FirebaseException? lastError;
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = Invitation.generateCode(random);
      final doc = _invitations.doc(code);
      try {
        final existing = await doc.get().timeout(_timeout);
        if (existing.exists) continue; // Code déjà pris : on en tire un autre.
        final invitation = Invitation(
          code: code,
          // Le parent qui a créé la fiche (aussi quand c'est le co-parent
          // qui invite) : c'est le chemin des données de l'enfant.
          parentId: child.parentId.isEmpty ? uid : child.parentId,
          childId: child.id,
          childName: child.firstName,
          expiresAt: DateTime.now().add(Invitation.validity),
          forParent: forParent,
        );
        await doc.set(invitation.toMap()).timeout(_timeout);
        return invitation;
      } on TimeoutException {
        throw const InvitationException('network');
      } on FirebaseException catch (error) {
        if (error.code == 'unavailable') {
          throw const InvitationException('network');
        }
        // `permission-denied` : le code a pu être pris entre-temps, on
        // réessaie avec un autre.
        debugPrint('Création du code $code impossible : $error');
        lastError = error;
      }
    }
    // Cinq refus de suite : ce n'est pas un code déjà pris, c'est le
    // serveur qui refuse (règles Firestore pas déployées, par exemple).
    if (lastError?.code == 'permission-denied') {
      debugPrint('Invitation refusée par les règles Firestore : $lastError');
      throw const InvitationException('denied');
    }
    throw const InvitationException('network');
  }

  /// Retire l'accès du thérapeute [therapistId] à [child] (marche aussi
  /// hors ligne).
  Future<void> removeTherapist(Child child, String therapistId) {
    return _sync.write([
      WriteOp.update('parents/${child.parentId}/children/${child.id}', {
        'therapeutes': [
          for (final id in child.therapists)
            if (id != therapistId) id,
        ],
      }),
    ]);
  }

  // ------------------------------------------------------------ thérapeute

  /// Les enfants que le thérapeute suit (tous parents confondus).
  Stream<List<Child>> watchMyChildren() {
    return _firestore
        .collectionGroup('children')
        .where('therapeutes', arrayContains: uid)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map(
                    (doc) => Child.fromMap(
                      doc.id,
                      doc.data(),
                      parentId: doc.reference.parent.parent?.id ?? '',
                    ),
                  )
                  .toList()
                ..sort((a, b) => a.firstName.compareTo(b.firstName)),
        );
  }

  /// Rejoint l'enfant de l'invitation [code]. Renvoie son prénom.
  /// Lève une [InvitationException] si le code ne marche pas.
  ///
  /// Un thérapeute utilise un code de thérapeute ; l'autre parent
  /// ([asParent], avec son prénom [name]) un code de parent. Un code de
  /// l'autre sorte est refusé (`wrongRole`), ici et par les règles.
  Future<String> joinWithCode(
    String code, {
    bool asParent = false,
    String name = '',
  }) async {
    code = code.trim();
    if (!Invitation.isValidCode(code)) {
      throw const InvitationException('invalidCode');
    }
    try {
      final snapshot = await _invitations
          .doc(code)
          .get(const GetOptions(source: Source.server))
          .timeout(_timeout);
      final data = snapshot.data();
      if (data == null) throw const InvitationException('notFound');
      final invitation = Invitation.fromMap(code, data);
      if (invitation.isExpired) throw const InvitationException('expired');
      if (invitation.forParent != asParent) {
        throw const InvitationException('wrongRole');
      }
      if (invitation.parentId == uid) {
        throw const InvitationException('ownChild');
      }

      // Les règles Firestore vérifient le code avant d'accepter.
      await _firestore
          .doc('parents/${invitation.parentId}/children/${invitation.childId}')
          .update(
            asParent
                ? {
                    'parents': FieldValue.arrayUnion([uid]),
                    'parentsNoms.$uid': name,
                    'invitation': code,
                  }
                : {
                    'therapeutes': FieldValue.arrayUnion([uid]),
                    'invitation': code,
                  },
          )
          .timeout(_timeout);

      // Code à usage unique.
      try {
        await snapshot.reference.delete().timeout(_timeout);
      } catch (error) {
        debugPrint('Invitation $code non supprimée : $error');
      }
      return invitation.childName;
    } on InvitationException {
      rethrow;
    } on TimeoutException {
      throw const InvitationException('network');
    } on FirebaseException catch (error) {
      throw InvitationException(switch (error.code) {
        'unavailable' => 'network',
        'permission-denied' => 'denied',
        _ => 'notFound',
      });
    }
  }
}

final therapistRepositoryProvider = Provider<TherapistRepository?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return TherapistRepository(
    FirebaseFirestore.instance,
    user.uid,
    ref.watch(syncServiceProvider),
  );
});

/// Les enfants suivis par le thérapeute connecté.
final therapistChildrenProvider = StreamProvider<List<Child>>((ref) {
  final repository = ref.watch(therapistRepositoryProvider);
  if (repository == null) return Stream.value(const []);
  return repository.watchMyChildren();
});

/// Le profil d'un thérapeute (nom et e-mail), pour la liste du parent.
final therapistProfileProvider =
    FutureProvider.family<TherapistProfile?, String>((ref, uid) async {
      final doc = await FirebaseFirestore.instance
          .collection(Collections.therapists)
          .doc(uid)
          .get();
      final data = doc.data();
      return data == null ? null : TherapistProfile.fromMap(uid, data);
    });

/// Les routines d'un enfant précis (lecture seule pour le thérapeute).
final childRoutinesProvider = StreamProvider.family<List<Routine>, ChildKey>((
  ref,
  key,
) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(const []);
  return RoutineRepository(
    FirebaseFirestore.instance,
    // Les enfants du parent n'ont pas `parentId` (c'est le chemin) : vide,
    // c'est un enfant du parent connecté.
    key.parentId.isEmpty ? user.uid : key.parentId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  ).watchRoutines(key.childId);
});

/// La fiche d'un enfant précis (réglages et progrès de « Compter »...),
/// pour son parent comme pour son thérapeute.
final childDocProvider = StreamProvider.family<Child?, ChildKey>((ref, key) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return Stream.value(null);
  final parentId = key.parentId.isEmpty ? user.uid : key.parentId;
  return FirebaseFirestore.instance
      .doc('parents/$parentId/children/${key.childId}')
      .snapshots()
      .map((doc) {
        final data = doc.data();
        return data == null
            ? null
            : Child.fromMap(doc.id, data, parentId: parentId);
      });
});

/// Les pictogrammes d'un enfant précis (pour afficher ses routines).
final childPictogramsProvider =
    StreamProvider.family<List<Pictogram>, ChildKey>((ref, key) {
      if (ref.watch(authStateProvider).value == null) {
        return Stream.value(const []);
      }
      return PictogramRepository(
        FirebaseFirestore.instance,
        key.parentId,
        ref.watch(localCacheProvider),
        ref.watch(syncServiceProvider),
      ).watchPictograms(key.childId);
    });
