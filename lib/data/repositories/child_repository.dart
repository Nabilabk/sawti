import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/child.dart';
import '../models/counting_profile.dart';
import '../models/pictogram.dart';
import '../models/progress.dart';
import '../models/routine.dart';
import '../pictograms_data.dart';
import '../routines_data.dart';
import '../sync/sync_service.dart';

/// Les enfants d'un parent, dans `parents/{parentId}/children`.
/// Une copie est gardée dans le cache Hive (clé = id du parent), et les
/// écritures passent par [SyncService] pour marcher sans Internet.
class ChildRepository {
  ChildRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  CollectionReference<Map<String, dynamic>> get _children =>
      _firestore.collection('parents').doc(parentId).collection('children');

  String _childPath(String childId) => 'parents/$parentId/children/$childId';

  /// La liste des enfants : d'abord celle du cache Hive, puis celle de
  /// Firestore à chaque changement.
  Stream<List<Child>> watchChildren() {
    return cacheThenRemote(
      cached: _cache.read<Child>(LocalCache.childrenBox, parentId),
      remote: _children
          .orderBy('firstName')
          .snapshots()
          .map(
            (snapshot) => (
              items: snapshot.docs
                  .map(
                    (doc) =>
                        Child.fromMap(doc.id, doc.data(), parentId: parentId),
                  )
                  .toList(),
              fromCache: snapshot.metadata.isFromCache,
            ),
          ),
      save: (children) =>
          _cache.write(LocalCache.childrenBox, parentId, children),
    );
  }

  /// Crée l'enfant, copie les pictogrammes de base dans
  /// `children/{childId}/pictograms` et ajoute la routine d'exemple
  /// « Matin ». Renvoie l'id du nouvel enfant.
  ///
  /// Tout est écrit en une fois (soit tout réussit, soit rien), et marche
  /// aussi sans Internet : l'envoi se fera au retour du réseau.
  Future<String> addChild({
    required String firstName,
    required int age,
    required String language,
    String photo = '',
    String avatar = '',
    String favoriteColor = '',
  }) async {
    // L'id est créé sur l'appareil : pas besoin du serveur.
    final childId = _children.doc().id;
    final routineId = _children.doc(childId).collection('routines').doc().id;
    final child = Child(
      id: childId,
      firstName: firstName,
      age: age,
      language: language,
      photo: photo,
      avatar: avatar,
      favoriteColor: favoriteColor,
    );
    final path = _childPath(childId);
    await _sync.write([
      WriteOp.set(path, child.toMap()),
      for (final pictogram in pictograms)
        WriteOp.set('$path/pictograms/${pictogram.id}', pictogram.toMap()),
      WriteOp.set('$path/routines/$routineId', morningRoutine.toMap()),
    ]);
    return childId;
  }

  /// Enregistre le plus haut niveau débloqué par l'enfant dans [game]
  /// (seul ce champ change ; marche sans Internet).
  Future<void> saveGameLevel(String childId, String game, int level) {
    return _sync.write([
      WriteOp.update(_childPath(childId), {'niveauxJeux.$game': level}),
    ]);
  }

  /// Réglages de l'espace « Compter » choisis par le parent : les objets à
  /// compter et la façon d'écrire les chiffres en arabe.
  Future<void> saveCountingSettings(
    String childId, {
    required String objects,
    required bool easternDigits,
  }) {
    return _sync.write([
      WriteOp.update(_childPath(childId), {
        'compter.objets': objects,
        'compter.chiffres': easternDigits ? 'orientaux' : 'occidentaux',
      }),
    ]);
  }

  /// Les réussites de suite de chaque nombre, après une partie de compter.
  Future<void> saveCountingStreaks(String childId, Map<int, int> streaks) {
    return _sync.write([
      WriteOp.update(_childPath(childId), {
        'compter.series': CountingProfile.streaksToMap(streaks),
      }),
    ]);
  }

  /// Modifie le prénom, l'âge, la langue et la photo. Les autres champs
  /// (comme la liste des thérapeutes) ne sont pas touchés.
  Future<void> updateProfile(Child child) {
    return _sync.write([
      WriteOp.update(_childPath(child.id), {
        'firstName': child.firstName,
        'age': child.age,
        'language': child.language,
        'photo': child.photo,
        'profil': {
          'avatar': child.avatar,
          'couleurPreferee': child.favoriteColor,
        },
      }),
    ]);
  }

  /// Supprime l'enfant et toutes ses sous-collections (pictogrammes,
  /// routines, progrès, histoires, humeurs, notes, objectifs, agrégats)
  /// (Firestore ne supprime pas les sous-collections tout seul).
  Future<void> deleteChild(String childId) async {
    final path = _childPath(childId);
    final subcollections = {
      'pictograms': _cache
          .read<Pictogram>(LocalCache.pictogramsBox, childId)
          .map((p) => p.id),
      'routines': _cache
          .read<Routine>(LocalCache.routinesBox, childId)
          .map((r) => r.id),
      'progress': _cache
          .read<Progress>(LocalCache.progressBox, childId)
          .map((p) => p.id),
      // Ids lus dans Firestore (ou son cache) seulement.
      'stories': const <String>[],
      'moods': const <String>[],
      'notes': const <String>[],
      'goals': const <String>[],
      'stats': const <String>[],
    };
    final ops = <WriteOp>[];
    for (final MapEntry(key: name, value: cachedIds)
        in subcollections.entries) {
      final ids = await _documentIds('$path/$name', cachedIds);
      ops.addAll([for (final id in ids) WriteOp.delete('$path/$name/$id')]);
    }
    ops.add(WriteOp.delete(path));
    await _sync.write(ops);
    await _cache.removeChild(childId);
  }

  /// Les ids des documents de [collectionPath] : ceux de Firestore (serveur
  /// ou son cache), ou à défaut ceux du cache Hive.
  Future<Set<String>> _documentIds(
    String collectionPath,
    Iterable<String> cachedIds,
  ) async {
    final ids = {...cachedIds};
    try {
      final snapshot = await _firestore
          .collection(collectionPath)
          .get()
          .timeout(const Duration(seconds: 5));
      ids.addAll(snapshot.docs.map((doc) => doc.id));
    } catch (error) {
      debugPrint('Lecture de $collectionPath impossible : $error');
    }
    return ids;
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final childRepositoryProvider = Provider<ChildRepository?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) return null;
  return ChildRepository(
    FirebaseFirestore.instance,
    user.uid,
    ref.watch(localCacheProvider),
    ref.watch(syncServiceProvider),
  );
});

/// Les enfants du parent connecté (liste vide si personne n'est connecté).
final childrenProvider = StreamProvider<List<Child>>((ref) {
  final repository = ref.watch(childRepositoryProvider);
  if (repository == null) return Stream.value(const []);
  return repository.watchChildren();
});

/// L'id de l'enfant choisi par le parent. Il est gardé sur l'appareil
/// pour retrouver le même enfant actif quand l'app est rouverte.
class SelectedChildId extends Notifier<String?> {
  static const String _key = 'selectedChildId';

  final _prefs = SharedPreferencesAsync();

  @override
  String? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final saved = await _prefs.getString(_key);
      // Le parent a pu choisir un enfant pendant la lecture : on le garde.
      if (state == null) state = saved;
    } catch (error) {
      // Stockage indisponible : le premier enfant sera actif.
      debugPrint("Lecture de l'enfant actif impossible : $error");
    }
  }

  Future<void> select(String? childId) async {
    state = childId;
    try {
      if (childId == null) {
        await _prefs.remove(_key);
      } else {
        await _prefs.setString(_key, childId);
      }
    } catch (error) {
      // Pas grave : le choix vaut quand même jusqu'à la fermeture de l'app.
      debugPrint("Sauvegarde de l'enfant actif impossible : $error");
    }
  }
}

final selectedChildIdProvider = NotifierProvider<SelectedChildId, String?>(
  SelectedChildId.new,
);

/// L'enfant actif : celui choisi par le parent, sinon le premier de la
/// liste, ou `null` s'il n'y a aucun enfant.
final selectedChildProvider = Provider<Child?>((ref) {
  final children = ref.watch(childrenProvider).value ?? const [];
  if (children.isEmpty) return null;
  final selectedId = ref.watch(selectedChildIdProvider);
  return children.firstWhere(
    (child) => child.id == selectedId,
    orElse: () => children.first,
  );
});
