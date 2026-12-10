import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'hive_adapters.dart';

/// Le cache local (Hive) : une copie des données Firestore sur l'appareil,
/// pour afficher tout de suite au démarrage et sans Internet.
///
/// Chaque boîte range des listes sous une clé :
/// - `children` : clé = id du parent ;
/// - `pictograms`, `routines`, `progress`, `stories`, `notes` : clé = id
///   de l'enfant ;
/// - `goals` : clé = `{id de l'enfant}|{semaine}` ;
/// - `pending` : les écritures en attente d'envoi.
class LocalCache {
  const LocalCache();

  static const String childrenBox = 'children';
  static const String pictogramsBox = 'pictograms';
  static const String routinesBox = 'routines';
  static const String progressBox = 'progress';
  static const String storiesBox = 'stories';
  static const String notesBox = 'notes';
  static const String goalsBox = 'goals';

  /// Phrases de « Parler » et tableaux « Je choisis » : rangés comme des
  /// listes de `Map` (pas d'adaptateur), clé = id de l'enfant.
  static const String sentencesBox = 'sentences';
  static const String choiceBoardsBox = 'choice_boards';

  /// Catégories créées par le parent (aussi des `Map`).
  static const String categoriesBox = 'categories';

  /// Agenda de l'enfant (des `Map`, dates en millisecondes), pour la
  /// recherche hors ligne de l'espace parent.
  static const String eventsBox = 'events';

  /// Galerie « Mes dessins » (des `Map` avec l'image en `data:`).
  static const String drawingsBox = 'drawings';

  /// Messages en images envoyés à l'enfant (des `Map`, dates en
  /// millisecondes), pour l'historique du parent.
  static const String messagesBox = 'messages';

  /// Badges gagnés (des `Map`, dates en millisecondes).
  static const String badgesBox = 'badges';

  /// Écritures pas encore envoyées à Firestore (voir `SyncService`).
  static const String pendingBox = 'pending';

  /// À augmenter à chaque changement d'un adaptateur Hive.
  static const int schemaVersion = 15;

  /// Petite boîte qui garde [schemaVersion].
  static const String _metaBox = 'meta';

  /// Les boîtes de l'espace enfant : ouvertes avant le premier écran.
  static const List<String> childBoxNames = [
    childrenBox,
    pictogramsBox,
    routinesBox,
    progressBox,
    storiesBox,
    sentencesBox,
    choiceBoardsBox,
    categoriesBox,
    badgesBox,
    pendingBox,
  ];

  /// Les boîtes de l'espace parent (notes, objectifs, agenda, dessins) :
  /// ouvertes juste après le premier affichage, pour démarrer plus vite.
  static const List<String> laterBoxNames = [
    notesBox,
    goalsBox,
    eventsBox,
    drawingsBox,
    messagesBox,
  ];

  static const List<String> boxNames = [...childBoxNames, ...laterBoxNames];

  /// À appeler une fois dans `main.dart`, avant `runApp` : seulement les
  /// boîtes de l'espace enfant. Les autres : [openRemainingBoxes], après
  /// le premier affichage.
  static Future<void> init() async {
    await Hive.initFlutter();
    registerHiveAdapters();
    await openBoxes(childBoxNames);
  }

  /// Ouvre les boîtes de l'espace parent ([laterBoxNames]). Tant qu'elles
  /// sont fermées, `read` renvoie une liste vide et Firestore prend le
  /// relais : rien ne casse si un écran les demande un peu tôt.
  static Future<void> openRemainingBoxes() => openBoxes(laterBoxNames);

  /// Ouvre les boîtes [names] (toutes par défaut). Une boîte illisible (par
  /// exemple après un changement d'adaptateur) est effacée : ce n'est
  /// qu'un cache, Firestore la remplira.
  static Future<void> openBoxes([List<String> names = boxNames]) async {
    await _dropOutdatedCache();
    for (final name in names) {
      if (Hive.isBoxOpen(name)) continue;
      try {
        await Hive.openBox<dynamic>(name);
      } catch (error) {
        debugPrint('Cache Hive « $name » illisible, il est vidé : $error');
        await Hive.deleteBoxFromDisk(name);
        await Hive.openBox<dynamic>(name);
      }
    }
  }

  /// Si les adaptateurs ont changé depuis la dernière ouverture, efface
  /// les anciennes boîtes (sauf `pending` : les écritures en attente ne
  /// passent pas par les adaptateurs et ne doivent pas être perdues).
  static Future<void> _dropOutdatedCache() async {
    try {
      final meta = await Hive.openBox<dynamic>(_metaBox);
      if (meta.get('version') == schemaVersion) return;
      for (final name in boxNames) {
        if (name == pendingBox) continue;
        if (Hive.isBoxOpen(name)) await Hive.box<dynamic>(name).close();
        await Hive.deleteBoxFromDisk(name);
      }
      await meta.put('version', schemaVersion);
    } catch (error) {
      debugPrint('Vérification de la version du cache impossible : $error');
    }
  }

  /// La liste rangée sous [key], ou une liste vide.
  List<T> read<T>(String box, String key) {
    if (!Hive.isBoxOpen(box)) return const [];
    final value = Hive.box<dynamic>(box).get(key);
    if (value is! List) return const [];
    return value.whereType<T>().toList();
  }

  /// Remplace la liste rangée sous [key]. Une erreur d'écriture n'empêche
  /// pas l'app de marcher : elle est seulement signalée.
  Future<void> write<T>(String box, String key, List<T> items) async {
    if (!Hive.isBoxOpen(box)) return;
    try {
      await Hive.box<dynamic>(box).put(key, items);
    } catch (error) {
      debugPrint('Écriture dans le cache « $box » impossible : $error');
    }
  }

  /// Oublie les pictogrammes, routines, progrès, histoires et notes d'un enfant
  /// supprimé.
  Future<void> removeChild(String childId) async {
    for (final box in [
      pictogramsBox,
      routinesBox,
      progressBox,
      storiesBox,
      notesBox,
      sentencesBox,
      choiceBoardsBox,
      categoriesBox,
      eventsBox,
      drawingsBox,
      messagesBox,
      badgesBox,
    ]) {
      if (Hive.isBoxOpen(box)) await Hive.box<dynamic>(box).delete(childId);
    }
    // Historique des choix « Je choisis » : clé `{childId}|choix`.
    if (Hive.isBoxOpen(choiceBoardsBox)) {
      await Hive.box<dynamic>(choiceBoardsBox).delete('$childId|choix');
    }
    // Objectifs : une clé par semaine, `{childId}|{semaine}`.
    if (Hive.isBoxOpen(goalsBox)) {
      final goals = Hive.box<dynamic>(goalsBox);
      await goals.deleteAll(
        goals.keys.where((key) => '$key'.startsWith('$childId|')).toList(),
      );
    }
  }

  /// Vide tout le cache (à la déconnexion du parent), y compris les
  /// écritures en attente : sans le parent connecté, Firestore les
  /// refuserait de toute façon.
  Future<void> clear() async {
    for (final box in boxNames) {
      if (Hive.isBoxOpen(box)) await Hive.box<dynamic>(box).clear();
    }
  }
}

final localCacheProvider = Provider<LocalCache>((ref) => const LocalCache());

/// Une liste lue dans Firestore, et si elle vient du cache de Firestore
/// (c'est-à-dire sans réponse du serveur).
typedef RemoteList<T> = ({List<T> items, bool fromCache});

/// Le motif « Hive d'abord, Firestore ensuite » :
/// 1. la liste [cached] (lue dans Hive) est affichée tout de suite ;
/// 2. chaque liste reçue de Firestore est affichée puis réécrite dans Hive
///    avec [save].
///
/// Sans Internet, Firestore peut d'abord répondre une liste vide depuis son
/// propre cache : dans ce cas, on garde ce que Hive connaît.
///
/// Écrit avec `Stream.multi` plutôt qu'avec `async*` : quand l'écran se
/// ferme, l'écoute Firestore s'arrête tout de suite (avec `async*`, elle
/// continuerait jusqu'au prochain changement dans Firestore).
Stream<List<T>> cacheThenRemote<T>({
  required List<T> cached,
  required Stream<RemoteList<T>> remote,
  required Future<void> Function(List<T> items) save,
}) {
  return Stream<List<T>>.multi((controller) {
    if (cached.isNotEmpty) controller.add(cached);
    var first = true;
    final subscription = remote.listen(
      (result) {
        final keepCached =
            first &&
            result.fromCache &&
            result.items.isEmpty &&
            cached.isNotEmpty;
        first = false;
        if (keepCached) return;
        controller.add(result.items);
        unawaited(save(result.items));
      },
      onError: controller.addError,
      onDone: controller.close,
    );
    controller
      ..onPause = subscription.pause
      ..onResume = subscription.resume
      ..onCancel = subscription.cancel;
  });
}
