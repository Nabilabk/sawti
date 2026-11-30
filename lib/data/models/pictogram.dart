/// Un pictogramme : une image et son mot en français et en arabe.
class Pictogram {
  const Pictogram({
    required this.id,
    required this.labelFr,
    required this.labelAr,
    required this.image,
    required this.category,
    this.audioUrl = '',
    this.role = '',
    this.articleFr = '',
    this.articleAr = '',
  });

  final String id;
  final String labelFr;
  final String labelAr;

  /// Chemin de l'image, par exemple `assets/pictograms/manger.webp`.
  final String image;

  /// Catégorie, par exemple `besoins`, `émotions` ou `personnes`.
  final String category;

  /// Voix enregistrée par le parent (`data:audio/mp4;base64,...` ou adresse
  /// `https://...`), vide sinon : la synthèse vocale lit alors le mot.
  final String audioUrl;

  bool get hasVoice => audioUrl.isNotEmpty;

  /// Rôle dans une phrase : `sujet` (je, maman), `verbe` (veux, mange),
  /// `objet`, `lieu`, `adjectif` ou `mot` (oui, merci). Vide : déduit de la
  /// catégorie (voir `sentenceRoleOf`).
  final String role;

  /// Petit mot placé devant le pictogramme dans une phrase : article
  /// (« une » pomme) ou préposition (« à l' » école, « إلى » المدرسة).
  final String articleFr;
  final String articleAr;

  Pictogram copyWith({String? audioUrl}) {
    return Pictogram(
      id: id,
      labelFr: labelFr,
      labelAr: labelAr,
      image: image,
      category: category,
      audioUrl: audioUrl ?? this.audioUrl,
      role: role,
      articleFr: articleFr,
      articleAr: articleAr,
    );
  }

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'labelFr': labelFr,
      'labelAr': labelAr,
      'image': image,
      'category': category,
      'audioUrl': audioUrl,
      if (role.isNotEmpty) 'role': role,
      if (articleFr.isNotEmpty) 'articleFr': articleFr,
      if (articleAr.isNotEmpty) 'articleAr': articleAr,
    };
  }

  factory Pictogram.fromMap(String id, Map<String, dynamic> map) {
    return Pictogram(
      id: id,
      labelFr: map['labelFr'] as String? ?? '',
      labelAr: map['labelAr'] as String? ?? '',
      image: map['image'] as String? ?? '',
      category: map['category'] as String? ?? '',
      audioUrl: map['audioUrl'] as String? ?? '',
      role: map['role'] as String? ?? '',
      articleFr: map['articleFr'] as String? ?? '',
      articleAr: map['articleAr'] as String? ?? '',
    );
  }
}
