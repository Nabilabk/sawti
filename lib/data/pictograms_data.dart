import 'models/pictogram.dart';

/// Les catégories du tableau, dans l'ordre d'affichage.
const List<String> pictogramCategories = [
  'besoins',
  'réponses',
  'personnes',
  'lieux',
  'émotions',
  'routine',
];

/// Les 26 pictogrammes de base (images ARASAAC dans assets/pictograms/).
const List<Pictogram> pictograms = [
  // Besoins
  Pictogram(id: 'manger', labelFr: 'manger', labelAr: 'أكل', image: 'assets/pictograms/manger.webp', category: 'besoins'),
  Pictogram(id: 'boire', labelFr: 'boire', labelAr: 'شرب', image: 'assets/pictograms/boire.webp', category: 'besoins'),
  Pictogram(id: 'eau', labelFr: 'eau', labelAr: 'ماء', image: 'assets/pictograms/eau.webp', category: 'besoins'),
  Pictogram(id: 'toilettes', labelFr: 'toilettes', labelAr: 'المرحاض', image: 'assets/pictograms/toilettes.webp', category: 'besoins'),
  Pictogram(id: 'dormir', labelFr: 'dormir', labelAr: 'نوم', image: 'assets/pictograms/dormir.webp', category: 'besoins'),
  Pictogram(id: 'jouer', labelFr: 'jouer', labelAr: 'لعب', image: 'assets/pictograms/jouer.webp', category: 'besoins'),
  Pictogram(id: 'jai_mal', labelFr: "j'ai mal", labelAr: 'أشعر بالألم', image: 'assets/pictograms/jai_mal.webp', category: 'besoins'),
  Pictogram(id: 'aide', labelFr: 'aide', labelAr: 'مساعدة', image: 'assets/pictograms/aide.webp', category: 'besoins'),

  // Réponses
  Pictogram(id: 'oui', labelFr: 'oui', labelAr: 'نعم', image: 'assets/pictograms/oui.webp', category: 'réponses'),
  Pictogram(id: 'non', labelFr: 'non', labelAr: 'لا', image: 'assets/pictograms/non.webp', category: 'réponses'),
  Pictogram(id: 'stop', labelFr: 'stop', labelAr: 'توقف', image: 'assets/pictograms/stop.webp', category: 'réponses'),
  Pictogram(id: 'merci', labelFr: 'merci', labelAr: 'شكراً', image: 'assets/pictograms/merci.webp', category: 'réponses'),

  // Personnes et lieux
  Pictogram(id: 'maman', labelFr: 'maman', labelAr: 'أمي', image: 'assets/pictograms/maman.webp', category: 'personnes'),
  Pictogram(id: 'papa', labelFr: 'papa', labelAr: 'أبي', image: 'assets/pictograms/papa.webp', category: 'personnes'),
  Pictogram(id: 'ecole', labelFr: 'école', labelAr: 'المدرسة', image: 'assets/pictograms/ecole.webp', category: 'lieux'),
  Pictogram(id: 'maison', labelFr: 'maison', labelAr: 'المنزل', image: 'assets/pictograms/maison.webp', category: 'lieux'),

  // Émotions
  Pictogram(id: 'content', labelFr: 'content', labelAr: 'سعيد', image: 'assets/pictograms/content.webp', category: 'émotions'),
  Pictogram(id: 'triste', labelFr: 'triste', labelAr: 'حزين', image: 'assets/pictograms/triste.webp', category: 'émotions'),
  Pictogram(id: 'en_colere', labelFr: 'en colère', labelAr: 'غاضب', image: 'assets/pictograms/en_colere.webp', category: 'émotions'),
  Pictogram(id: 'peur', labelFr: 'peur', labelAr: 'خائف', image: 'assets/pictograms/peur.webp', category: 'émotions'),

  // Routine (étapes de la routine « Matin »)
  Pictogram(id: 'reveil', labelFr: 'réveil', labelAr: 'استيقاظ', image: 'assets/pictograms/reveil.webp', category: 'routine'),
  Pictogram(id: 'se_laver', labelFr: 'se laver', labelAr: 'اغتسال', image: 'assets/pictograms/se_laver.webp', category: 'routine'),
  Pictogram(id: 's_habiller', labelFr: "s'habiller", labelAr: 'ارتداء الملابس', image: 'assets/pictograms/s_habiller.webp', category: 'routine'),
  Pictogram(id: 'petit_dejeuner', labelFr: 'petit-déjeuner', labelAr: 'فطور الصباح', image: 'assets/pictograms/petit_dejeuner.webp', category: 'routine'),
  Pictogram(id: 'se_brosser_les_dents', labelFr: 'se brosser les dents', labelAr: 'تنظيف الأسنان', image: 'assets/pictograms/se_brosser_les_dents.webp', category: 'routine'),
  Pictogram(id: 'cartable', labelFr: 'cartable', labelAr: 'المحفظة', image: 'assets/pictograms/cartable.webp', category: 'routine'),
];