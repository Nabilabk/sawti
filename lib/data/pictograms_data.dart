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
  Pictogram(id: 'manger', labelFr: 'manger', labelAr: 'أكل', image: 'assets/pictograms/manger.png', category: 'besoins'),
  Pictogram(id: 'boire', labelFr: 'boire', labelAr: 'شرب', image: 'assets/pictograms/boire.png', category: 'besoins'),
  Pictogram(id: 'eau', labelFr: 'eau', labelAr: 'ماء', image: 'assets/pictograms/eau.png', category: 'besoins'),
  Pictogram(id: 'toilettes', labelFr: 'toilettes', labelAr: 'المرحاض', image: 'assets/pictograms/toilettes.png', category: 'besoins'),
  Pictogram(id: 'dormir', labelFr: 'dormir', labelAr: 'نوم', image: 'assets/pictograms/dormir.png', category: 'besoins'),
  Pictogram(id: 'jouer', labelFr: 'jouer', labelAr: 'لعب', image: 'assets/pictograms/jouer.png', category: 'besoins'),
  Pictogram(id: 'jai_mal', labelFr: "j'ai mal", labelAr: 'أشعر بالألم', image: 'assets/pictograms/jai_mal.png', category: 'besoins'),
  Pictogram(id: 'aide', labelFr: 'aide', labelAr: 'مساعدة', image: 'assets/pictograms/aide.png', category: 'besoins'),

  // Réponses
  Pictogram(id: 'oui', labelFr: 'oui', labelAr: 'نعم', image: 'assets/pictograms/oui.png', category: 'réponses'),
  Pictogram(id: 'non', labelFr: 'non', labelAr: 'لا', image: 'assets/pictograms/non.png', category: 'réponses'),
  Pictogram(id: 'stop', labelFr: 'stop', labelAr: 'توقف', image: 'assets/pictograms/stop.png', category: 'réponses'),
  Pictogram(id: 'merci', labelFr: 'merci', labelAr: 'شكراً', image: 'assets/pictograms/merci.png', category: 'réponses'),

  // Personnes et lieux
  Pictogram(id: 'maman', labelFr: 'maman', labelAr: 'أمي', image: 'assets/pictograms/maman.png', category: 'personnes'),
  Pictogram(id: 'papa', labelFr: 'papa', labelAr: 'أبي', image: 'assets/pictograms/papa.png', category: 'personnes'),
  Pictogram(id: 'ecole', labelFr: 'école', labelAr: 'المدرسة', image: 'assets/pictograms/ecole.png', category: 'lieux'),
  Pictogram(id: 'maison', labelFr: 'maison', labelAr: 'المنزل', image: 'assets/pictograms/maison.png', category: 'lieux'),

  // Émotions
  Pictogram(id: 'content', labelFr: 'content', labelAr: 'سعيد', image: 'assets/pictograms/content.png', category: 'émotions'),
  Pictogram(id: 'triste', labelFr: 'triste', labelAr: 'حزين', image: 'assets/pictograms/triste.png', category: 'émotions'),
  Pictogram(id: 'en_colere', labelFr: 'en colère', labelAr: 'غاضب', image: 'assets/pictograms/en_colere.png', category: 'émotions'),
  Pictogram(id: 'peur', labelFr: 'peur', labelAr: 'خائف', image: 'assets/pictograms/peur.png', category: 'émotions'),

  // Routine (étapes de la routine « Matin »)
  Pictogram(id: 'reveil', labelFr: 'réveil', labelAr: 'استيقاظ', image: 'assets/pictograms/reveil.png', category: 'routine'),
  Pictogram(id: 'se_laver', labelFr: 'se laver', labelAr: 'اغتسال', image: 'assets/pictograms/se_laver.png', category: 'routine'),
  Pictogram(id: 's_habiller', labelFr: "s'habiller", labelAr: 'ارتداء الملابس', image: 'assets/pictograms/s_habiller.png', category: 'routine'),
  Pictogram(id: 'petit_dejeuner', labelFr: 'petit-déjeuner', labelAr: 'فطور الصباح', image: 'assets/pictograms/petit_dejeuner.png', category: 'routine'),
  Pictogram(id: 'se_brosser_les_dents', labelFr: 'se brosser les dents', labelAr: 'تنظيف الأسنان', image: 'assets/pictograms/se_brosser_les_dents.png', category: 'routine'),
  Pictogram(id: 'cartable', labelFr: 'cartable', labelAr: 'المحفظة', image: 'assets/pictograms/cartable.png', category: 'routine'),
];