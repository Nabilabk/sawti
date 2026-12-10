/// Un dessin terminé par l'enfant (« J'ai fini »), dans
/// `parents/{parentId}/children/{childId}/drawings/{id}`.
///
/// L'image est une petite image rangée dans le document lui-même
/// (`data:image/png;base64,...` ou `image/jpeg`), comme les photos des
/// pictogrammes : pas besoin de Firebase Storage (forfait payant Blaze),
/// et la galerie marche hors ligne.
class Drawing {
  const Drawing({
    required this.id,
    required this.image,
    required this.kind,
    required this.createdAt,
    this.page = '',
    this.frame = '',
    this.pictogramIds = const [],
    this.textFr = '',
    this.textAr = '',
    this.favorite = false,
    this.shown = false,
    this.offFridge = false,
    this.reaction = '',
    this.reactionVoice = '',
    this.durationSeconds = 0,
    this.colorCount = 0,
    this.stampCount = 0,
  });

  /// Dessin libre sur la toile blanche.
  static const String kindFree = 'libre';

  /// Page à colorier ([page] = id de la page).
  static const String kindColoring = 'coloriage';

  /// « Dessine avec moi » ([page] = id du dessin guidé).
  static const String kindGuided = 'guide';

  /// Réactions que le parent peut envoyer.
  static const String reactionHeart = 'coeur';
  static const String reactionStar = 'etoile';
  static const String reactionThumb = 'pouce';
  static const List<String> reactions = [
    reactionHeart,
    reactionStar,
    reactionThumb,
  ];

  final String id;

  /// `data:image/...;base64,...`, lu par `PictogramImage`.
  final String image;

  /// [kindFree], [kindColoring] ou [kindGuided].
  final String kind;

  /// Id de la page à colorier ou du dessin guidé ; vide pour un dessin
  /// libre.
  final String page;
  final DateTime createdAt;

  /// Cadre choisi par l'enfant (voir `drawingFrames`), vide sans cadre.
  final String frame;

  /// « C'est quoi, ton dessin ? » : les pictogrammes choisis par l'enfant,
  /// et la phrase lue (« Mon dessin : une maison et un soleil »).
  final List<String> pictogramIds;
  final String textFr;
  final String textAr;

  /// Étoile mise par l'enfant sur son frigo.
  final bool favorite;

  /// « Montrer à mes parents » : mis en avant dans la galerie du parent.
  final bool shown;

  /// L'enfant l'a enlevé de son frigo : il ne le voit plus, mais le
  /// parent (et le thérapeute) le voient toujours et peuvent le remettre.
  final bool offFridge;

  /// Réaction du parent ([reactions]) et sa voix (`data:audio/...`).
  final String reaction;
  final String reactionVoice;

  /// Pour le parent : temps passé, couleurs et tampons utilisés.
  final int durationSeconds;
  final int colorCount;
  final int stampCount;

  bool get isColoring => kind == kindColoring;
  bool get isGuided => kind == kindGuided;
  bool get hasReaction => reaction.isNotEmpty || reactionVoice.isNotEmpty;

  String text(String language) => language == 'ar' ? textAr : textFr;

  /// Pour Firestore et pour le cache Hive (date en millisecondes). L'id
  /// est le nom du document.
  Map<String, dynamic> toMap() => {
    'image': image,
    'type': kind,
    if (page.isNotEmpty) 'page': page,
    'creeLe': createdAt.millisecondsSinceEpoch,
    if (frame.isNotEmpty) 'cadre': frame,
    if (pictogramIds.isNotEmpty) 'pictogrammes': pictogramIds,
    if (textFr.isNotEmpty) 'texteFr': textFr,
    if (textAr.isNotEmpty) 'texteAr': textAr,
    if (favorite) 'favori': true,
    if (shown) 'montre': true,
    if (offFridge) 'horsFrigo': true,
    if (reaction.isNotEmpty) 'reaction': reaction,
    if (reactionVoice.isNotEmpty) 'reactionVoix': reactionVoice,
    if (durationSeconds > 0) 'duree': durationSeconds,
    if (colorCount > 0) 'couleurs': colorCount,
    if (stampCount > 0) 'tampons': stampCount,
  };

  factory Drawing.fromMap(String id, Map<dynamic, dynamic> map) {
    final created = map['creeLe'];
    int number(String key) => (map[key] as num?)?.toInt() ?? 0;
    return Drawing(
      id: id,
      image: map['image'] as String? ?? '',
      kind: map['type'] as String? ?? kindFree,
      page: map['page'] as String? ?? '',
      createdAt: created is num
          ? DateTime.fromMillisecondsSinceEpoch(created.toInt())
          : DateTime.fromMillisecondsSinceEpoch(0),
      frame: map['cadre'] as String? ?? '',
      pictogramIds: [
        for (final p in map['pictogrammes'] as List? ?? const []) '$p',
      ],
      textFr: map['texteFr'] as String? ?? '',
      textAr: map['texteAr'] as String? ?? '',
      favorite: map['favori'] as bool? ?? false,
      shown: map['montre'] as bool? ?? false,
      offFridge: map['horsFrigo'] as bool? ?? false,
      reaction: map['reaction'] as String? ?? '',
      reactionVoice: map['reactionVoix'] as String? ?? '',
      durationSeconds: number('duree'),
      colorCount: number('couleurs'),
      stampCount: number('tampons'),
    );
  }
}

/// Ce que l'enfant a choisi à « J'ai fini », avec ce qui sert au parent.
class DrawingDetails {
  const DrawingDetails({
    this.frame = '',
    this.pictogramIds = const [],
    this.textFr = '',
    this.textAr = '',
    this.shown = false,
    this.durationSeconds = 0,
    this.colorCount = 0,
    this.stampCount = 0,
  });

  final String frame;
  final List<String> pictogramIds;
  final String textFr;
  final String textAr;
  final bool shown;
  final int durationSeconds;
  final int colorCount;
  final int stampCount;
}
