import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../../core/constants/collections.dart';

/// Une ancienne photo de profil d'un enfant.
class AvatarPhoto {
  const AvatarPhoto({
    required this.id,
    required this.photo,
    required this.date,
  });

  final String id;

  /// `data:image/jpeg;base64,...`
  final String photo;

  /// Dernière fois qu'elle a été utilisée.
  final DateTime date;
}

/// L'historique des photos de profil d'un enfant, dans
/// `parents/{parentId}/children/{childId}/avatar_photos/{id}` : le parent
/// peut remettre une ancienne photo sans la reprendre. Séparé du document
/// de l'enfant, qui reste léger (une seule photo affichée).
class AvatarPhotosRepository {
  AvatarPhotosRepository(this._firestore, this.parentId);

  final FirebaseFirestore _firestore;
  final String parentId;

  /// Nombre de photos gardées dans l'historique.
  static const int maxPhotos = 8;

  CollectionReference<Map<String, dynamic>> _photos(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.avatarPhotos);
  }

  /// L'identifiant d'une photo est calculé à partir de son contenu : la
  /// même photo enregistrée deux fois n'est gardée qu'une fois.
  static String idOf(String photo) =>
      sha1.convert(utf8.encode(photo)).toString();

  /// Ajoute [photo] à l'historique (ou la remet en tête si elle y est
  /// déjà), puis ne garde que les [maxPhotos] plus récentes.
  Future<void> save(String childId, String photo, {DateTime? date}) async {
    if (!photo.startsWith('data:')) return;
    try {
      await _photos(childId).doc(idOf(photo)).set({
        'photo': photo,
        'date': Timestamp.fromDate(date ?? DateTime.now()),
      });
      final all = await _photos(childId)
          .orderBy('date', descending: true)
          .get();
      for (final old in all.docs.skip(maxPhotos)) {
        await old.reference.delete();
      }
    } catch (error) {
      debugPrint('Historique des photos non mis à jour : $error');
    }
  }

  Future<void> delete(String childId, String id) async {
    try {
      await _photos(childId).doc(id).delete();
    } catch (error) {
      debugPrint('Photo non supprimée de l\'historique : $error');
    }
  }

  /// Les photos de l'historique, de la plus récente à la plus ancienne.
  Stream<List<AvatarPhoto>> watch(String childId) {
    return _photos(childId)
        .orderBy('date', descending: true)
        .limit(maxPhotos)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              if (doc.data()['photo'] case final String photo)
                AvatarPhoto(
                  id: doc.id,
                  photo: photo,
                  date:
                      (doc.data()['date'] as Timestamp?)?.toDate() ??
                      DateTime.fromMillisecondsSinceEpoch(0),
                ),
          ],
        );
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final avatarPhotosRepositoryProvider = Provider<AvatarPhotosRepository?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return AvatarPhotosRepository(FirebaseFirestore.instance, user.uid);
});

/// L'historique des photos d'un enfant (liste vide sans parent connecté).
final avatarPhotosProvider = StreamProvider.family<List<AvatarPhoto>, String>((
  ref,
  childId,
) {
  final repository = ref.watch(avatarPhotosRepositoryProvider);
  if (repository == null) return Stream.value(const []);
  return repository.watch(childId);
});
