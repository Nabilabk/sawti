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
  });

  /// Dessin libre sur la toile blanche.
  static const String kindFree = 'libre';

  /// Page à colorier ([page] = id de la page).
  static const String kindColoring = 'coloriage';

  final String id;

  /// `data:image/...;base64,...`, lu par `PictogramImage`.
  final String image;

  /// [kindFree] ou [kindColoring].
  final String kind;

  /// Id de la page à colorier, vide pour un dessin libre.
  final String page;
  final DateTime createdAt;

  bool get isColoring => kind == kindColoring;

  /// Pour Firestore et pour le cache Hive (date en millisecondes). L'id
  /// est le nom du document.
  Map<String, dynamic> toMap() => {
    'image': image,
    'type': kind,
    if (page.isNotEmpty) 'page': page,
    'creeLe': createdAt.millisecondsSinceEpoch,
  };

  factory Drawing.fromMap(String id, Map<dynamic, dynamic> map) {
    final created = map['creeLe'];
    return Drawing(
      id: id,
      image: map['image'] as String? ?? '',
      kind: map['type'] as String? ?? kindFree,
      page: map['page'] as String? ?? '',
      createdAt: created is num
          ? DateTime.fromMillisecondsSinceEpoch(created.toInt())
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
