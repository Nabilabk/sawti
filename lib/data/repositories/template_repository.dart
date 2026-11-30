import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/parent/auth_service.dart';
import '../models/pictogram.dart';
import '../models/shared_template.dart';
import '../sentence_words.dart';
import '../sync/sync_service.dart';
import 'child_repository.dart';
import '../../core/constants/collections.dart';
import '../../core/constants/limits.dart';

/// Ordre de la bibliothèque : les plus utilisés ou les plus récents.
enum TemplateSort { popular, recent }

/// Une page de résultats et de quoi demander la suivante.
typedef TemplatePage = ({
  List<SharedTemplate> items,
  DocumentSnapshot<Map<String, dynamic>>? cursor,
  bool hasMore,
});

/// Le modèle ne peut pas être envoyé : une image n'est pas partageable,
/// ou il est vide.
class InvalidTemplateException implements Exception {
  const InvalidTemplateException();
}

/// La bibliothèque de modèles partagés, collection publique
/// `templates/{id}` (voir `firestore.rules`) :
/// - tout parent connecté lit ;
/// - seul l'auteur crée, modifie et supprime ses modèles ;
/// - les autres peuvent seulement ajouter 1 au compteur d'utilisations,
///   ou signaler un modèle une fois (masqué au 3e signalement).
///
/// L'ajout d'un modèle à un enfant passe par [SyncService] : il marche
/// sans Internet une fois le modèle affiché.
class TemplateRepository {
  TemplateRepository(this._firestore, this.uid, this.ownerId, this._sync);

  final FirebaseFirestore _firestore;

  /// Le parent connecté (auteur des modèles qu'il partage).
  final String uid;

  /// Le parent qui a créé la fiche de l'enfant (lui-même, ou l'autre
  /// parent pour un co-parent) : c'est chez lui que la copie est rangée.
  final String ownerId;
  final SyncService _sync;

  static const int pageSize = 20;

  /// Délai pour les écritures qui demandent Internet (partage,
  /// signalement).
  static const Duration _timeout = Timeouts.write;

  CollectionReference<Map<String, dynamic>> get _templates =>
      _firestore.collection(Collections.templates);

  // ------------------------------------------------------------ lecture

  /// Une page de modèles de [type] non masqués, triés par [sort], après
  /// [after] (la page précédente).
  Future<TemplatePage> fetchPage(
    TemplateType type,
    TemplateSort sort, {
    DocumentSnapshot<Map<String, dynamic>>? after,
  }) async {
    var query = _templates
        .where('type', isEqualTo: type.id)
        .where('masque', isEqualTo: false);
    query = sort == TemplateSort.popular
        ? query
              .orderBy('utilisations', descending: true)
              .orderBy('creeLe', descending: true)
        : query.orderBy('creeLe', descending: true);
    if (after != null) query = query.startAfterDocument(after);
    final snapshot = await query.limit(pageSize).get();
    return (
      items: [
        for (final doc in snapshot.docs)
          if (SharedTemplate.fromMap(doc.id, doc.data()) case final t?
              when t.isValid)
            t,
      ],
      cursor: snapshot.docs.isEmpty ? after : snapshot.docs.last,
      hasMore: snapshot.docs.length == pageSize,
    );
  }

  // ------------------------------------------------------------ partage

  /// Envoie [template] dans la bibliothèque et renvoie son id. Lève une
  /// [InvalidTemplateException] s'il contient une image personnelle.
  Future<String> share(SharedTemplate template) async {
    if (!template.isValid || template.auteurId != uid) {
      throw const InvalidTemplateException();
    }
    final doc = _templates.doc();
    await doc.set(template.toNewDocument()).timeout(_timeout);
    return doc.id;
  }

  /// Supprime un modèle (seulement le sien, vérifié par les règles).
  Future<void> delete(SharedTemplate template) {
    return _templates.doc(template.id).delete().timeout(_timeout);
  }

  /// Signale [template] : une fois par parent. Au 3e signalement, il est
  /// masqué pour tout le monde. Renvoie `false` s'il était déjà signalé
  /// par ce parent.
  Future<bool> report(SharedTemplate template) {
    final ref = _templates.doc(template.id);
    return _firestore
        .runTransaction<bool>((transaction) async {
          final snapshot = await transaction.get(ref);
          final data = snapshot.data();
          if (data == null) return false;
          final reporters = [
            for (final id in data['signalePar'] as List? ?? const []) '$id',
          ];
          if (reporters.contains(uid)) return false;
          final count = ((data['signalements'] as num?)?.toInt() ?? 0) + 1;
          transaction.update(ref, {
            'signalements': count,
            'signalePar': [...reporters, uid],
            'masque': count >= SharedTemplate.maxReports,
          });
          return true;
        })
        .timeout(_timeout);
  }

  // -------------------------------------------------------------- ajout

  /// Copie [template] chez l'enfant [childId] (routine, histoire, phrase
  /// prête ou tableau), avec les pictogrammes qui lui manquent
  /// ([knownPictogramIds] : ceux qu'il a déjà). La copie est ensuite
  /// modifiable comme les autres. [routineName] : nom de la routine
  /// (titre dans la langue du parent).
  Future<void> addToChild(
    SharedTemplate template, {
    required String childId,
    required Set<String> knownPictogramIds,
    required String routineName,
  }) async {
    final child = Collections.childPath(ownerId, childId);
    String newPath(String collection) =>
        '$child/$collection/${_firestore.collection('$child/$collection').doc().id}';

    List<WriteOp> pictogramOps(List<Pictogram> pictograms) {
      // Les mots de « Parler » sont fournis par l'app : rien à copier.
      final skip = {...knownPictogramIds, for (final w in sentenceWords) w.id};
      final seen = <String>{};
      return [
        for (final p in pictograms)
          if (p.id.isNotEmpty && !skip.contains(p.id) && seen.add(p.id))
            WriteOp.set('$child/${Collections.pictograms}/${p.id}', p.toMap()),
      ];
    }

    final List<WriteOp> ops;
    switch (template.type) {
      case TemplateType.routine:
        final copy = template.toRoutine(routineName);
        ops = [
          ...pictogramOps(copy.pictograms),
          WriteOp.set(newPath(Collections.routines), copy.item.toMap()),
        ];
      case TemplateType.story:
        ops = [
          WriteOp.set(newPath(Collections.stories), template.toStory().toMap()),
        ];
      case TemplateType.sentence:
        final copy = template.toSentence();
        ops = [
          ...pictogramOps(copy.pictograms),
          WriteOp.set(
            '$child/${Collections.sentences}/${copy.item.id}',
            copy.item.toMap(),
          ),
        ];
      case TemplateType.firstThen:
        final copy = template.toFirstThen();
        ops = [
          ...pictogramOps(copy.pictograms),
          WriteOp.set(newPath(Collections.choiceBoards), copy.item.toMap()),
        ];
    }
    await _sync.write(ops);
    // Le compteur n'est pas essentiel : sans Internet, Firestore l'enverra
    // plus tard, et une erreur ne doit pas annuler l'ajout.
    unawaited(
      _templates
          .doc(template.id)
          .update({'utilisations': FieldValue.increment(1)})
          .catchError((_) {}),
    );
  }
}

/// Le dépôt du parent connecté, ou `null` si personne n'est connecté.
final templateRepositoryProvider = Provider<TemplateRepository?>((ref) {
  final uid = ref.watch(authStateProvider).value?.uid;
  final ownerId = ref.watch(dataOwnerIdProvider);
  if (uid == null || ownerId == null) return null;
  return TemplateRepository(
    FirebaseFirestore.instance,
    uid,
    ownerId,
    ref.watch(syncServiceProvider),
  );
});
