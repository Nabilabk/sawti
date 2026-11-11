import '../models/sticker.dart';

/// Les 10 autocollants, du premier (5 étoiles) au dernier (50 étoiles).
/// Les noms sont des données, comme les libellés des pictogrammes.
const List<Sticker> stickers = [
  Sticker(
    id: 'etoile',
    image: 'assets/stickers/etoile.png',
    nameFr: 'Étoile',
    nameAr: 'نجمة',
    starsRequired: 5,
  ),
  Sticker(
    id: 'soleil',
    image: 'assets/stickers/soleil.png',
    nameFr: 'Soleil',
    nameAr: 'شمس',
    starsRequired: 10,
  ),
  Sticker(
    id: 'arc_en_ciel',
    image: 'assets/stickers/arc_en_ciel.png',
    nameFr: 'Arc-en-ciel',
    nameAr: 'قوس قزح',
    starsRequired: 15,
  ),
  Sticker(
    id: 'ballon',
    image: 'assets/stickers/ballon.png',
    nameFr: 'Ballon',
    nameAr: 'بالون',
    starsRequired: 20,
  ),
  Sticker(
    id: 'fleur',
    image: 'assets/stickers/fleur.png',
    nameFr: 'Fleur',
    nameAr: 'زهرة',
    starsRequired: 25,
  ),
  Sticker(
    id: 'papillon',
    image: 'assets/stickers/papillon.png',
    nameFr: 'Papillon',
    nameAr: 'فراشة',
    starsRequired: 30,
  ),
  Sticker(
    id: 'ourson',
    image: 'assets/stickers/ourson.png',
    nameFr: 'Ourson',
    nameAr: 'دبدوب',
    starsRequired: 35,
  ),
  Sticker(
    id: 'poisson',
    image: 'assets/stickers/poisson.png',
    nameFr: 'Poisson',
    nameAr: 'سمكة',
    starsRequired: 40,
  ),
  Sticker(
    id: 'fusee',
    image: 'assets/stickers/fusee.png',
    nameFr: 'Fusée',
    nameAr: 'صاروخ',
    starsRequired: 45,
  ),
  Sticker(
    id: 'coeur',
    image: 'assets/stickers/coeur.png',
    nameFr: 'Cœur',
    nameAr: 'قلب',
    starsRequired: 50,
  ),
];