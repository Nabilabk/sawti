import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/monitoring.dart';
import '../local/local_cache.dart';
import '../models/pictogram.dart';
import '../pictograms_data.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Les pictogrammes d'un enfant, dans
/// `parents/{parentId}/children/{childId}/pictograms`.
///
/// Les photos du parent sont rangées dans le document lui-même, sous forme
/// de texte (`data:image/jpeg;base64,...`) : pas besoin de Firebase Storage,
/// qui demande le forfait payant Blaze.
///
/// Une copie est gardée dans le cache Hive (clé = id de l'enfant), et les
/// écritures passent par [SyncService] pour marcher sans Internet.
class PictogramRepository {
  PictogramRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  /// Taille maximale d'une photo. Un document Firestore ne peut pas
  /// dépasser 1 Mo, et le texte base64 est un tiers plus long que la photo.
  static const int maxPhotoBytes = SizeLimits.photoBytes;

  /// Taille maximale de la photo et de la voix réunies, en caractères.
  static const int maxDocumentChars = SizeLimits.pictogramDocumentChars;

  CollectionReference<Map<String, dynamic>> _pictograms(String childId) {
    return _firestore
        .collection(Collections.parents)
        .doc(parentId)
        .collection(Collections.children)
        .doc(childId)
        .collection(Collections.pictograms);
  }

  /// Les pictogrammes de l'enfant : ceux de base dans l'ordre du tableau,
  /// puis ceux ajoutés par le parent. D'abord ceux du cache Hive, puis
  /// ceux de Firestore à chaque changement.
  Stream<List<Pictogram>> watchPictograms(String childId) {
    return cacheThenRemote(
      cached: _cache.read<Pictogram>(LocalCache.pictogramsBox, childId),
      remote: _pictograms(childId).snapshots().map((snapshot) {
        final list = snapshot.docs
            .map((doc) => Pictogram.fromMap(doc.id, doc.data()))
            .toList();
        list.sort((a, b) => _rank(a).compareTo(_rank(b)));
        return (items: list, fromCache: snapshot.metadata.isFromCache);
      }),
      save: (list) => _cache.write(LocalCache.pictogramsBox, childId, list),
    );
  }

  /// Position dans le tableau de base ; les ajouts du parent vont à la fin.
  static int _rank(Pictogram pictogram) {
    final index = pictograms.indexWhere((base) => base.id == pictogram.id);
    return index == -1 ? pictograms.length : index;
  }

  /// Enregistre le pictogramme avec sa [photo] dans Firestore.
  /// Lève une [ArgumentError] si la photo dépasse [maxPhotoBytes].
  ///
  /// [audioUrl] : voix du parent (`data:audio/...`), vide pour la voix de
  /// l'app. Renvoie le pictogramme créé.
  Future<Pictogram> addPictogram({
    required String childId,
    required String labelFr,
    required String labelAr,
    required String category,
    required Uint8List photo,
    String mimeType = 'image/jpeg',
    String audioUrl = '',
  }) async {
    if (photo.length > maxPhotoBytes) {
      throw ArgumentError('Photo trop lourde : ${photo.length} octets.');
    }
    final doc = _pictograms(childId).doc();
    final pictogram = Pictogram(
      id: doc.id,
      labelFr: labelFr,
      labelAr: labelAr,
      image: 'data:$mimeType;base64,${base64Encode(photo)}',
      category: category,
      audioUrl: audioUrl,
    );
    // Photo et voix sont dans le même document (1 Mo au plus).
    if (pictogram.image.length + audioUrl.length > maxDocumentChars) {
      throw ArgumentError('Pictogramme trop lourd.');
    }
    await _sync.write([WriteOp.set(doc.path, pictogram.toMap())]);
    await Monitoring.pictoAjoute(source: 'photo');
    return pictogram;
  }

  /// Ajoute un pictogramme ARASAAC : l'image reste une adresse https
  /// (mise en cache sur l'appareil par PictogramImage).
  /// Renvoie le pictogramme créé.
  Future<Pictogram> addPictogramFromUrl({
    required String childId,
    required String labelFr,
    required String labelAr,
    required String category,
    required String imageUrl,
    String audioUrl = '',
  }) async {
    final doc = _pictograms(childId).doc();
    final pictogram = Pictogram(
      id: doc.id,
      labelFr: labelFr,
      labelAr: labelAr,
      image: imageUrl,
      category: category,
      audioUrl: audioUrl,
    );
    await _sync.write([WriteOp.set(doc.path, pictogram.toMap())]);
    await Monitoring.pictoAjoute(source: 'arasaac');
    return pictogram;
  }

  /// Copie dans le tableau de l'enfant un pictogramme fourni par l'app
  /// (aliment, activité…) : il sert ensuite partout, par exemple comme
  /// étape de routine, avec le même id.
  Future<void> savePictogram(String childId, Pictogram pictogram) {
    return _sync.write([
      WriteOp.set(
        _pictograms(childId).doc(pictogram.id).path,
        pictogram.toMap(),
      ),
    ]);
  }

  /// Taille maximale d'une voix enregistrée (5 s en AAC : environ 30 Ko).
  static const int maxVoiceBytes = SizeLimits.voiceBytes;

  /// Enregistre la voix du parent sur le pictogramme, dans le champ
  /// `audioUrl`. Comme les photos, le son est rangé dans le document
  /// (`data:audio/mp4;base64,...`) : pas besoin de Firebase Storage
  /// (forfait payant Blaze), et la voix marche hors ligne.
  /// Lève une [ArgumentError] si le son dépasse [maxVoiceBytes].
  Future<void> setVoice({
    required String childId,
    required String pictogramId,
    required Uint8List audio,
    String mimeType = 'audio/mp4',
  }) async {
    if (audio.length > maxVoiceBytes) {
      throw ArgumentError('Voix trop lourde : ${audio.length} octets.');
    }
    await _sync.write([
      WriteOp.update(_pictograms(childId).doc(pictogramId).path, {
        'audioUrl': 'data:$mimeType;base64,${base64Encode(audio)}',
      }),
    ]);
  }

  /// Retire la voix du parent : le mot est de nouveau lu par la synthèse
  /// vocale.
  Future<void> removeVoice(String childId, String pictogramId) {
    return _sync.write([
      WriteOp.update(_pictograms(childId).doc(pictogramId).path, {
        'audioUrl': '',
      }),
    ]);
  }

  /// Retire le pictogramme du tableau de l'enfant (avec sa photo, qui est
  /// dans le document).
  Future<void> deletePictogram(String childId, String pictogramId) {
    return _sync.write([
      WriteOp.delete(_pictograms(childId).doc(pictogramId).path),
    ]);
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final pictogramRepositoryProvider = Provider<PictogramRepository?>((ref) {
  // Pour un co-parent : chez le parent qui a créé la fiche de l'enfant.
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (ownerId == null) return null;
  return PictogramRepository(
    FirebaseFirestore.instance,
    ownerId,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les pictogrammes de l'enfant actif (liste vide s'il n'y en a pas).
final pictogramsProvider = StreamProvider<List<Pictogram>>((ref) {
  final repository = ref.watch(pictogramRepositoryProvider);
  final childId = ref.watch(selectedChildProvider.select((child) => child?.id));
  if (repository == null || childId == null) return Stream.value(const []);
  return repository.watchPictograms(childId);
});
