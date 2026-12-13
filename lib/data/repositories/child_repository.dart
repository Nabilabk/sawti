import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/home_layout.dart';
import '../../features/parent/auth_service.dart';
import '../local/local_cache.dart';
import '../models/child.dart';
import '../models/counting_profile.dart';
import '../models/pictogram.dart';
import '../models/progress.dart';
import '../models/routine.dart';
import '../models/setup_answers.dart';
import '../pictograms_data.dart';
import '../routines_data.dart';
import '../sync/sync_service.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Les enfants d'un parent, dans `parents/{parentId}/children`, et ceux
/// d'un autre parent qui l'a invité (co-parent, champ `parents`).
/// Une copie est gardée dans le cache Hive (clé = id du parent), et les
/// écritures passent par [SyncService] pour marcher sans Internet.
class ChildRepository {
  ChildRepository(this._firestore, this.parentId, this._cache, this._sync);

  final FirebaseFirestore _firestore;

  /// Le parent connecté.
  final String parentId;
  final LocalCache _cache;
  final SyncService _sync;

  /// Enfant → parent qui a créé la fiche (le chemin de ses données), pour
  /// les enfants partagés par un autre parent.
  final Map<String, String> _owners = {};

  CollectionReference<Map<String, dynamic>> get _children => _firestore
      .collection(Collections.parents)
      .doc(parentId)
      .collection(Collections.children);

  String _childPath(String childId) =>
      'parents/${_owners[childId] ?? parentId}/children/$childId';

  /// La liste des enfants : d'abord celle du cache Hive, puis celle de
  /// Firestore à chaque changement (les siens, puis ceux partagés avec
  /// lui).
  Stream<List<Child>> watchChildren() {
    final cached = _cache.read<Child>(LocalCache.childrenBox, parentId);
    _remember(cached);
    final own = _children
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
        );
    final shared = _firestore
        .collectionGroup('children')
        .where('parents', arrayContains: parentId)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              Child.fromMap(
                doc.id,
                doc.data(),
                parentId: doc.reference.parent.parent?.id ?? '',
              ),
          ],
        );
    return cacheThenRemote(
      cached: cached,
      remote: _withShared(own, shared).map((result) {
        _remember(result.items);
        return result;
      }),
      save: (children) =>
          _cache.write(LocalCache.childrenBox, parentId, children),
    );
  }

  void _remember(List<Child> children) {
    for (final child in children) {
      if (child.parentId.isNotEmpty) _owners[child.id] = child.parentId;
    }
  }

  /// Les enfants du parent, suivis de ceux partagés avec lui. Les enfants
  /// partagés ne bloquent jamais la liste : sans réponse (pas encore
  /// arrivée, règles pas déployées...), elle est vide.
  static Stream<RemoteList<Child>> _withShared(
    Stream<RemoteList<Child>> own,
    Stream<List<Child>> shared,
  ) {
    return Stream<RemoteList<Child>>.multi((controller) {
      RemoteList<Child>? lastOwn;
      var lastShared = const <Child>[];
      void emit() {
        final mine = lastOwn;
        if (mine == null) return;
        final ids = {for (final child in mine.items) child.id};
        final others = [
          for (final child in lastShared)
            if (!ids.contains(child.id)) child,
        ]..sort((a, b) => a.firstName.compareTo(b.firstName));
        controller.add((
          items: [...mine.items, ...others],
          fromCache: mine.fromCache,
        ));
      }

      final ownSubscription = own.listen(
        (value) {
          lastOwn = value;
          emit();
        },
        onError: controller.addError,
        onDone: controller.close,
      );
      final sharedSubscription = shared.listen(
        (value) {
          lastShared = value;
          emit();
        },
        onError: (Object error) =>
            debugPrint('Enfants partagés illisibles : $error'),
      );
      controller.onCancel = () async {
        await ownSubscription.cancel();
        await sharedSubscription.cancel();
      };
    });
  }

  /// Retire le co-parent [uid] de [child] : un parent retire l'accès de
  /// l'autre, ou un co-parent quitte la fiche (marche sans Internet).
  Future<void> removeParent(Child child, String uid) {
    return _sync.write([
      WriteOp.update(_childPath(child.id), {
        'parents': [
          for (final id in child.parents)
            if (id != uid) id,
        ],
        'parentsNoms': {
          for (final MapEntry(:key, :value) in child.parentNames.entries)
            if (key != uid) key: value,
        },
      }),
    ]);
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
    final routineId = _children
        .doc(childId)
        .collection(Collections.routines)
        .doc()
        .id;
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

  /// Les réussites de suite de chaque lettre, après une partie de
  /// « Lettres ».
  Future<void> saveLetterStreaks(String childId, Map<String, int> streaks) {
    return _sync.write([
      WriteOp.update(_childPath(childId), {'lettres.series': streaks}),
    ]);
  }

  /// Cartes de l'accueil choisies par le parent (champ `profil.accueil`).
  Future<void> saveHomeLayout(String childId, HomeLayout layout) {
    return _sync.write([
      WriteOp.update(_childPath(childId), {'profil.accueil': layout.toMap()}),
    ]);
  }

  /// Configuration intelligente : les réponses du questionnaire et les
  /// cartes de l'accueil qui en découlent, en une seule écriture.
  Future<void> saveSetup(
    String childId,
    SetupAnswers answers,
    HomeLayout layout,
  ) {
    return _sync.write([
      WriteOp.update(_childPath(childId), {
        'profil.questionnaire': answers.toMap(),
        'profil.accueil': layout.toMap(),
      }),
    ]);
  }

  /// Temps passé aujourd'hui dans chaque espace (secondes), pour les
  /// statistiques (contrôle parental). Marche sans Internet.
  Future<void> saveUsage(
    String childId,
    String date,
    Map<String, int> seconds,
  ) {
    return _sync.write([
      WriteOp.set('${_childPath(childId)}/usage/$date', {
        'date': date,
        'secondes': seconds,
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
        // Champ par champ : ne pas écraser profil.accueil.
        'profil.avatar': child.avatar,
        'profil.couleurPreferee': child.favoriteColor,
      }),
    ]);
  }

  /// Supprime l'enfant et toutes ses sous-collections (pictogrammes,
  /// routines, progrès, histoires, humeurs, notes, objectifs, agrégats)
  /// (Firestore ne supprime pas les sous-collections tout seul).
  Future<void> deleteChild(String childId) async {
    // Un co-parent ne supprime pas la fiche d'un autre parent : il la
    // quitte (voir [removeParent]).
    final owner = _owners[childId];
    if (owner != null && owner != parentId) {
      throw StateError('Fiche partagée : seul son créateur la supprime.');
    }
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
      'usage': const <String>[],
      Collections.emergency: const <String>[],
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
          .timeout(Timeouts.read);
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

/// Le parent dont les données de l'enfant actif dépendent : celui qui a
/// créé sa fiche (pour un co-parent, l'autre parent), sinon le parent
/// connecté. `null` si personne n'est connecté.
final dataOwnerIdProvider = Provider<String?>((ref) {
  final uid = ref.watch(authStateProvider.select((user) => user.value?.uid));
  if (uid == null) return null;
  final owner = ref.watch(
    selectedChildProvider.select((child) => child?.parentId),
  );
  return owner == null || owner.isEmpty ? uid : owner;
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
