/// Un pictogramme : une image et son mot en français et en arabe.
class Pictogram {
  const Pictogram({
    required this.id,
    required this.labelFr,
    required this.labelAr,
    required this.image,
    required this.category,
    this.audioUrl = '',
  });

  final String id;
  final String labelFr;
  final String labelAr;

  /// Chemin de l'image, par exemple `assets/pictograms/manger.png`.
  final String image;

  /// Catégorie, par exemple `besoins`, `émotions` ou `personnes`.
  final String category;

  /// Voix enregistrée par le parent (`data:audio/mp4;base64,...` ou adresse
  /// `https://...`), vide sinon : la synthèse vocale lit alors le mot.
  final String audioUrl;

  bool get hasVoice => audioUrl.isNotEmpty;

  /// L'id n'est pas stocké dans le document : c'est le nom du document.
  Map<String, dynamic> toMap() {
    return {
      'labelFr': labelFr,
      'labelAr': labelAr,
      'image': image,
      'category': category,
      'audioUrl': audioUrl,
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
    );
  }
}
