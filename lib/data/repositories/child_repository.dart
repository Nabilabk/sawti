import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/child.dart';
import '../pictograms_data.dart';
import '../routines_data.dart';

/// Les enfants d'un parent, dans `parents/{parentId}/children`.
/// Une copie est gardée dans le cache Hive (clé = id du parent).
class ChildRepository {
  ChildRepository(this._firestore, this.parentId, this._cache);

  final FirebaseFirestore _firestore;
  final String parentId;
  final LocalCache _cache;

  CollectionReference<Map<String, dynamic>> get _children =>
      _firestore.collection('parents').doc(parentId).collection('children');

  /// La liste des enfants : d'abord celle du cache Hive, puis celle de
  /// Firestore à chaque changement.
  Stream<List<Child>> watchChildren() {
    return cacheThenRemote(
      cached: _cache.read<Child>(LocalCache.childrenBox, parentId),
      remote: _children.orderBy('firstName').snapshots().map(
            (snapshot) => (
              items: snapshot.docs
                  .map((doc) => Child.fromMap(doc.id, doc.data()))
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
  Future<String> addChild({
    required String firstName,
    required int age,
    required String language,
  }) async {
    final childDoc = _children.doc();
    final child = Child(
      id: childDoc.id,
      firstName: firstName,
      age: age,
      language: language,
    );

    // Tout est écrit en une fois : soit tout réussit, soit rien.
    final batch = _firestore.batch();
    batch.set(childDoc, child.toMap());
    for (final pictogram in pictograms) {
      batch.set(
        childDoc.collection('pictograms').doc(pictogram.id),
        pictogram.toMap(),
      );
    }
    batch.set(childDoc.collection('routines').doc(), morningRoutine.toMap());
    await batch.commit();
    return child.id;
  }

  Future<void> updateChild(Child child) {
    return _children.doc(child.id).update(child.toMap());
  }

  /// Supprime l'enfant, ses pictogrammes et ses routines (Firestore ne
  /// supprime pas les sous-collections tout seul).
  Future<void> deleteChild(String childId) async {
    final childDoc = _children.doc(childId);
    final pictos = await childDoc.collection('pictograms').get();
    final routines = await childDoc.collection('routines').get();
    final batch = _firestore.batch();
    for (final doc in [...pictos.docs, ...routines.docs]) {
      batch.delete(doc.reference);
    }
    batch.delete(childDoc);
    await batch.commit();
    await _cache.removeChild(childId);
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

final selectedChildIdProvider =
    NotifierProvider<SelectedChildId, String?>(SelectedChildId.new);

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
