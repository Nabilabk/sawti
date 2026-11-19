import 'package:cloud_firestore/cloud_firestore.dart';

/// Une page d'une histoire sociale : une image et une phrase courte en
/// français et en arabe, avec éventuellement la voix du parent.
class StoryPage {
  const StoryPage({
    required this.image,
    required this.texteFr,
    required this.texteAr,
    this.audioUrl = '',
  });

  /// `data:image/...;base64,...` (photo), `https://...` (ARASAAC) ou
  /// `assets/...` (pictogramme de base) : lu par `PictogramImage`.
  final String image;
  final String texteFr;
  final String texteAr;

  /// Voix du parent (`data:audio/...;base64,...`), ou vide : la phrase est
  /// alors lue par la synthèse vocale.
  final String audioUrl;

  bool get hasVoice => audioUrl.isNotEmpty;

  /// La phrase dans la langue [language] (`fr` ou `ar`).
  String text(String language) => language == 'ar' ? texteAr : texteFr;

  StoryPage copyWith({
    String? image,
    String? texteFr,
    String? texteAr,
    String? audioUrl,
  }) {
    return StoryPage(
      image: image ?? this.image,
      texteFr: texteFr ?? this.texteFr,
      texteAr: texteAr ?? this.texteAr,
      audioUrl: audioUrl ?? this.audioUrl,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'image': image,
      'texteFr': texteFr,
      'texteAr': texteAr,
      'audioUrl': audioUrl,
    };
  }

  factory StoryPage.fromMap(Map<String, dynamic> map) {
    return StoryPage(
      image: map['image'] as String? ?? '',
      texteFr: map['texteFr'] as String? ?? '',
      texteAr: map['texteAr'] as String? ?? '',
      audioUrl: map['audioUrl'] as String? ?? '',
    );
  }
}

/// Une histoire sociale d'un enfant (« Je vais chez le médecin »).
/// Stockée dans Firestore sous
/// `parents/{parentId}/children/{childId}/stories/{id}`.
class Story {
  const Story({
    required this.id,
    required this.titreFr,
    required this.titreAr,
    required this.pages,
    required this.creeLe,
    this.modeleId = '',
  });

  /// Vide pour une histoire pas encore enregistrée.
  final String id;

  /// Le titre en français et en arabe (champs `titreFr` et `titreAr`).
  final String titreFr;
  final String titreAr;

  /// Les pages, dans l'ordre de lecture.
  final List<StoryPage> pages;
  final DateTime creeLe;

  /// Id de l'histoire modèle d'origine, ou vide si le parent l'a créée.
  final String modeleId;

  /// Le titre dans la [language] demandée (`fr` ou `ar`), ou l'autre s'il
  /// n'a pas été écrit.
  String titre(String language) {
    final wanted = language == 'ar' ? titreAr : titreFr;
    return wanted.isNotEmpty ? wanted : (language == 'ar' ? titreFr : titreAr);
  }

  /// Nom enregistré dans les progrès quand l'histoire est lue jusqu'au
  /// bout (le même quelle que soit la langue de l'enfant, pour que les
  /// objectifs de type « histoire » le retrouvent).
  String get progressName => titre('fr');

  /// Image de couverture : celle de la première page (vide sans page).
  String get cover => pages.isEmpty ? '' : pages.first.image;

  Story copyWith({
    String? id,
    String? titreFr,
    String? titreAr,
    List<StoryPage>? pages,
    DateTime? creeLe,
    String? modeleId,
  }) {
    return Story(
      id: id ?? this.id,
      titreFr: titreFr ?? this.titreFr,
      titreAr: titreAr ?? this.titreAr,
      pages: pages ?? this.pages,
      creeLe: creeLe ?? this.creeLe,
      modeleId: modeleId ?? this.modeleId,
    );
  }

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'titreFr': titreFr,
      'titreAr': titreAr,
      'pages': [for (final page in pages) page.toMap()],
      'creeLe': Timestamp.fromDate(creeLe),
      if (modeleId.isNotEmpty) 'modeleId': modeleId,
    };
  }

  factory Story.fromMap(String id, Map<String, dynamic> map) {
    final pages = map['pages'] as List<dynamic>? ?? const [];
    final date = map['creeLe'];
    return Story(
      id: id,
      // `titre` : ancien champ unique (histoires créées avant les deux
      // langues), repris comme titre français.
      titreFr: map['titreFr'] as String? ?? map['titre'] as String? ?? '',
      titreAr: map['titreAr'] as String? ?? '',
      pages: [
        for (final page in pages)
          StoryPage.fromMap(Map<String, dynamic>.from(page as Map)),
      ],
      creeLe: date is Timestamp
          ? date.toDate()
          : date is DateTime
          ? date
          : DateTime.fromMillisecondsSinceEpoch(0),
      modeleId: map['modeleId'] as String? ?? '',
    );
  }
}
