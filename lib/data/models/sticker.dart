/// Un autocollant que l'enfant débloque en gagnant des étoiles.
class Sticker {
  const Sticker({
    required this.id,
    required this.image,
    required this.nameFr,
    required this.nameAr,
    required this.starsRequired,
  });

  /// Identifiant unique, sans espace ni accent (par exemple `arc_en_ciel`).
  final String id;

  /// Chemin de l'image dans `assets/stickers/`.
  final String image;

  final String nameFr;
  final String nameAr;

  /// Total d'étoiles à atteindre pour le débloquer.
  final int starsRequired;

  /// Le nom dans la langue demandée : `fr` ou `ar`.
  String name(String language) => language == 'ar' ? nameAr : nameFr;
}