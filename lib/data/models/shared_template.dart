import 'package:cloud_firestore/cloud_firestore.dart';

import '../pictograms_data.dart';
import '../sentence_words.dart';
import 'choice_board.dart';
import 'pictogram.dart';
import 'routine.dart';
import 'sentence.dart';
import 'story.dart';

/// Les sortes de modèles de la bibliothèque partagée : la valeur stockée
/// dans le champ `type` de `templates/{id}`.
enum TemplateType {
  routine('routine'),
  story('histoire'),
  sentence('phrase'),
  firstThen('dabord');

  const TemplateType(this.id);

  final String id;

  static TemplateType? fromId(String id) {
    for (final type in values) {
      if (type.id == id) return type;
    }
    return null;
  }
}

/// Une image qu'on a le droit de partager : un pictogramme ARASAAC (adresse
/// `https://…arasaac.org/…`) ou un pictogramme fourni par l'app
/// (`assets/…`). Les photos du parent (`data:image/…`) et toute autre
/// adresse ne sont jamais partagées.
bool isShareableImage(String image) {
  final uri = Uri.tryParse(image);
  if (image.startsWith('assets/')) return true;
  return uri != null &&
      uri.scheme == 'https' &&
      (uri.host == 'arasaac.org' || uri.host.endsWith('.arasaac.org'));
}

/// Catégories qu'un autre enfant connaît forcément (celles de l'app). Une
/// catégorie créée par le parent n'existe pas chez les autres : le
/// pictogramme copié va alors dans « activités ».
final Set<String> _appCategories = {
  ...pictogramCategories,
  ...addableCategories,
  sentenceCategoryWords,
  sentenceCategoryLinks,
};

/// Un pictogramme rangé dans un modèle : ses mots et son image, sans la
/// voix du parent (personnelle) ni sa catégorie personnelle.
Map<String, dynamic> templatePictogram(Pictogram p) => {
  'id': p.id,
  'labelFr': p.labelFr,
  'labelAr': p.labelAr,
  'image': p.image,
  'category': _appCategories.contains(p.category)
      ? p.category
      : sentenceCategoryActivities,
  if (p.role.isNotEmpty) 'role': p.role,
  if (p.articleFr.isNotEmpty) 'articleFr': p.articleFr,
  if (p.articleAr.isNotEmpty) 'articleAr': p.articleAr,
};

Pictogram _pictogramOf(dynamic map) {
  final data = Map<String, dynamic>.from(map as Map);
  return Pictogram.fromMap('${data['id'] ?? ''}', data);
}

/// Ce qu'on obtient en ajoutant un modèle à un enfant : l'élément à
/// enregistrer et les pictogrammes qu'il utilise.
typedef TemplateCopy<T> = ({T item, List<Pictogram> pictograms});

/// Un modèle partagé par une famille, dans la collection publique
/// `templates/{id}` : une routine, une histoire, une phrase ou un tableau
/// « D'abord / Ensuite ».
///
/// Il ne contient que des pictogrammes ARASAAC ou de l'app (voir
/// [isShareableImage]) et aucun nom : seul l'uid de l'auteur est gardé,
/// pour que lui seul puisse le modifier ou le supprimer.
class SharedTemplate {
  const SharedTemplate({
    required this.id,
    required this.type,
    required this.titreFr,
    required this.titreAr,
    required this.contenu,
    required this.auteurId,
    required this.creeLe,
    this.utilisations = 0,
    this.signalements = 0,
    this.signalePar = const [],
  });

  /// Un modèle signalé ce nombre de fois est masqué.
  static const int maxReports = 3;

  /// Longueur maximale d'un titre (vérifiée aussi par les règles).
  static const int maxTitleLength = 80;

  /// Vide pour un modèle pas encore envoyé.
  final String id;
  final TemplateType type;
  final String titreFr;
  final String titreAr;

  /// Le contenu, selon le [type] (voir les constructeurs `from…`).
  final Map<String, dynamic> contenu;

  /// L'uid du parent qui l'a partagé (jamais affiché).
  final String auteurId;
  final DateTime creeLe;

  /// Nombre de fois où un parent l'a ajouté à son enfant.
  final int utilisations;
  final int signalements;

  /// Les parents qui l'ont signalé (chacun une seule fois).
  final List<String> signalePar;

  bool get hidden => signalements >= maxReports;

  String titre(String language) {
    final wanted = language == 'ar' ? titreAr : titreFr;
    return wanted.isNotEmpty ? wanted : (language == 'ar' ? titreFr : titreAr);
  }

  /// Tous les pictogrammes du modèle, dans l'ordre (pour l'aperçu).
  List<Pictogram> get pictograms {
    switch (type) {
      case TemplateType.routine:
        return [
          for (final step in contenu['etapes'] as List? ?? const [])
            _pictogramOf((step as Map)['picto']),
          for (final p in contenu['recompenses'] as List? ?? const [])
            _pictogramOf(p),
        ];
      case TemplateType.sentence:
        return [
          for (final p in contenu['pictogrammes'] as List? ?? const [])
            _pictogramOf(p),
        ];
      case TemplateType.firstThen:
        return [
          if (contenu['dabord'] != null) _pictogramOf(contenu['dabord']),
          for (final p in contenu['ensuite'] as List? ?? const [])
            _pictogramOf(p),
        ];
      case TemplateType.story:
        return const [];
    }
  }

  /// Les images du modèle, dans l'ordre (pages d'une histoire, sinon les
  /// pictogrammes).
  List<String> get images => type == TemplateType.story
      ? [
          for (final page in contenu['pages'] as List? ?? const [])
            '${(page as Map)['image'] ?? ''}',
        ]
      : [for (final p in pictograms) p.image];

  /// Nombre d'étapes, de pages ou de mots.
  int get size => images.length;

  /// Vrai s'il reste quelque chose à partager et que toutes les images
  /// sont partageables.
  bool get hasContent =>
      images.isNotEmpty &&
      (type != TemplateType.firstThen || contenu['dabord'] is Map) &&
      images.every(isShareableImage);

  /// Contenu partageable et au moins un titre (vérifié avant l'envoi et à
  /// la lecture : un modèle abîmé n'est pas proposé).
  bool get isValid =>
      hasContent && (titreFr.trim().isNotEmpty || titreAr.trim().isNotEmpty);

  /// Le même modèle avec d'autres titres (choisis dans l'aperçu).
  SharedTemplate withTitles(String fr, String ar) => SharedTemplate(
    id: id,
    type: type,
    titreFr: fr.trim(),
    titreAr: ar.trim(),
    contenu: contenu,
    auteurId: auteurId,
    creeLe: creeLe,
    utilisations: utilisations,
    signalements: signalements,
    signalePar: signalePar,
  );

  /// Le même modèle ajouté une fois de plus (mise à jour de l'écran).
  SharedTemplate usedOnceMore() => SharedTemplate(
    id: id,
    type: type,
    titreFr: titreFr,
    titreAr: titreAr,
    contenu: contenu,
    auteurId: auteurId,
    creeLe: creeLe,
    utilisations: utilisations + 1,
    signalements: signalements,
    signalePar: signalePar,
  );

  // ------------------------------------------------------------ partage

  /// Une routine en modèle. Les étapes dont le pictogramme est une photo
  /// (ou introuvable) sont retirées : [skipped] en donne le nombre.
  static ({SharedTemplate template, int skipped}) fromRoutine(
    Routine routine,
    Map<String, Pictogram> pictogramsById, {
    required String auteurId,
    required String titreFr,
    required String titreAr,
  }) {
    var skipped = 0;
    final steps = <Map<String, dynamic>>[];
    for (final step in routine.steps) {
      final p = pictogramsById[step.pictogramId];
      if (p == null || !isShareableImage(p.image)) {
        skipped++;
        continue;
      }
      steps.add({'picto': templatePictogram(p), 'duree': step.durationMinutes});
    }
    final rewards = [
      for (final id in routine.rewardIds)
        if (pictogramsById[id] case final p? when isShareableImage(p.image))
          templatePictogram(p),
    ];
    return (
      template: SharedTemplate(
        id: '',
        type: TemplateType.routine,
        titreFr: titreFr,
        titreAr: titreAr,
        contenu: {
          'moment': routine.moment,
          'etapes': steps,
          if (rewards.isNotEmpty) 'recompenses': rewards,
        },
        auteurId: auteurId,
        creeLe: DateTime.now(),
      ),
      skipped: skipped,
    );
  }

  /// Une histoire en modèle, sans les voix du parent. Les pages illustrées
  /// par une photo sont retirées.
  static ({SharedTemplate template, int skipped}) fromStory(
    Story story, {
    required String auteurId,
  }) {
    final pages = [
      for (final page in story.pages)
        if (isShareableImage(page.image))
          {
            'image': page.image,
            'texteFr': page.texteFr,
            'texteAr': page.texteAr,
          },
    ];
    return (
      template: SharedTemplate(
        id: '',
        type: TemplateType.story,
        titreFr: story.titreFr,
        titreAr: story.titreAr,
        contenu: {'pages': pages},
        auteurId: auteurId,
        creeLe: DateTime.now(),
      ),
      skipped: story.pages.length - pages.length,
    );
  }

  /// Une phrase en modèle. Une phrase avec une photo ne peut pas être
  /// partagée à moitié : le résultat n'est alors pas valide.
  static ({SharedTemplate template, int skipped}) fromSentence(
    Sentence sentence,
    List<Pictogram> pictograms, {
    required String auteurId,
  }) {
    final words = sentence.resolve(pictograms);
    final shareable = [
      for (final p in words)
        if (isShareableImage(p.image)) templatePictogram(p),
    ];
    final skipped = words.length - shareable.length;
    return (
      template: SharedTemplate(
        id: '',
        type: TemplateType.sentence,
        titreFr: sentence.texteFr,
        titreAr: sentence.texteAr,
        contenu: {'pictogrammes': skipped == 0 ? shareable : const []},
        auteurId: auteurId,
        creeLe: DateTime.now(),
      ),
      skipped: skipped,
    );
  }

  /// Un tableau « D'abord / Ensuite » en modèle. Les récompenses en photo
  /// sont retirées ; une tâche en photo rend le modèle non valide.
  static ({SharedTemplate template, int skipped}) fromFirstThen(
    ChoiceBoard board,
    Map<String, Pictogram> pictogramsById, {
    required String auteurId,
    required String titreFr,
    required String titreAr,
  }) {
    final first = pictogramsById[board.firstId];
    final shareableFirst = first != null && isShareableImage(first.image)
        ? templatePictogram(first)
        : null;
    final firstOk = shareableFirst != null;
    final then = [
      for (final id in board.optionIds)
        if (pictogramsById[id] case final p? when isShareableImage(p.image))
          templatePictogram(p),
    ];
    return (
      template: SharedTemplate(
        id: '',
        type: TemplateType.firstThen,
        titreFr: titreFr,
        titreAr: titreAr,
        contenu: {
          'dabord': ?shareableFirst,
          'ensuite': firstOk ? then : const [],
        },
        auteurId: auteurId,
        creeLe: DateTime.now(),
      ),
      skipped: (firstOk ? 0 : 1) + (board.optionIds.length - then.length),
    );
  }

  // -------------------------------------------------------------- ajout

  /// La routine à ajouter à un enfant (modifiable ensuite), nommée [name].
  TemplateCopy<Routine> toRoutine(String name) {
    final steps = [
      for (final step in contenu['etapes'] as List? ?? const [])
        Map<String, dynamic>.from(step as Map),
    ];
    final stepPictos = [for (final s in steps) _pictogramOf(s['picto'])];
    final rewards = [
      for (final p in contenu['recompenses'] as List? ?? const [])
        _pictogramOf(p),
    ];
    return (
      item: Routine(
        id: '',
        name: name,
        moment: routineMoments.containsKey(contenu['moment'])
            ? contenu['moment'] as String
            : 'matin',
        steps: [
          for (var i = 0; i < steps.length; i++)
            RoutineStep(
              pictogramId: stepPictos[i].id,
              durationMinutes: (steps[i]['duree'] as num?)?.toInt() ?? 5,
            ),
        ],
        rewardIds: [for (final r in rewards.take(Routine.maxRewards)) r.id],
      ),
      pictograms: [...stepPictos, ...rewards],
    );
  }

  /// L'histoire à ajouter à un enfant. Ses images sont des adresses ou des
  /// `assets/` : aucun pictogramme à copier.
  Story toStory() {
    return Story(
      id: '',
      titreFr: titreFr,
      titreAr: titreAr,
      pages: [
        for (final page in contenu['pages'] as List? ?? const [])
          StoryPage.fromMap(Map<String, dynamic>.from(page as Map)),
      ],
      creeLe: DateTime.now(),
      modeleId: '$libraryOriginPrefix$id',
    );
  }

  /// La phrase à ajouter aux phrases prêtes d'un enfant.
  TemplateCopy<Sentence> toSentence() {
    final words = pictograms;
    return (
      item: Sentence(
        pictogramIds: [for (final p in words) p.id],
        texteFr: titreFr,
        texteAr: titreAr,
        favorite: true,
        fromParent: true,
      ),
      pictograms: words,
    );
  }

  /// Le tableau « D'abord / Ensuite » à ajouter à un enfant.
  TemplateCopy<ChoiceBoard> toFirstThen() {
    final first = _pictogramOf(contenu['dabord']);
    final then = [
      for (final p in contenu['ensuite'] as List? ?? const []) _pictogramOf(p),
    ];
    return (
      item: ChoiceBoard(
        id: '',
        firstId: first.id,
        optionIds: [for (final p in then.take(ChoiceBoard.maxOptions)) p.id],
        createdAt: DateTime.now(),
      ),
      pictograms: [first, ...then],
    );
  }

  /// Début du `modeleId` d'une histoire venue de la bibliothèque.
  static const String libraryOriginPrefix = 'bibliotheque:';

  // ----------------------------------------------------------- Firestore

  /// Le document envoyé à la création (compteurs à zéro, date du serveur).
  Map<String, dynamic> toNewDocument() => {
    'type': type.id,
    'titreFr': titreFr.trim(),
    'titreAr': titreAr.trim(),
    'contenu': contenu,
    'auteurId': auteurId,
    'utilisations': 0,
    'signalements': 0,
    'signalePar': const <String>[],
    'masque': false,
    'creeLe': FieldValue.serverTimestamp(),
  };

  /// `null` si le type est inconnu (modèle d'une version plus récente).
  static SharedTemplate? fromMap(String id, Map<String, dynamic> map) {
    final type = TemplateType.fromId(map['type'] as String? ?? '');
    if (type == null) return null;
    final date = map['creeLe'];
    return SharedTemplate(
      id: id,
      type: type,
      titreFr: map['titreFr'] as String? ?? '',
      titreAr: map['titreAr'] as String? ?? '',
      contenu: Map<String, dynamic>.from(map['contenu'] as Map? ?? const {}),
      auteurId: map['auteurId'] as String? ?? '',
      creeLe: date is Timestamp ? date.toDate() : DateTime.now(),
      utilisations: (map['utilisations'] as num?)?.toInt() ?? 0,
      signalements: (map['signalements'] as num?)?.toInt() ?? 0,
      signalePar: [
        for (final uid in map['signalePar'] as List? ?? const []) '$uid',
      ],
    );
  }
}
