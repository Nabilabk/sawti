
import '../models/pictogram.dart';

/// Les 35 pictogrammes de base d'AutiConnect.
/// 20 pictogrammes initiaux + 15 pictogrammes de routine.
///
/// Les identifiants sont uniques.
/// Certains pictogrammes de routine réutilisent une image
/// déjà présente dans une autre catégorie.

const List<Pictogram> basePictograms = [

  // ==========================================
  // 1. BESOINS (8 pictogrammes)
  // ==========================================

  Pictogram(
    id: 'manger',
    labelFr: 'manger',
    labelAr: 'أكل',
    image: 'assets/pictograms/manger.png',
    category: 'besoins',
  ),
  Pictogram(
    id: 'boire',
    labelFr: 'boire',
    labelAr: 'شرب',
    image: 'assets/pictograms/boire.png',
    category: 'besoins',
  ),
  Pictogram(
    id: 'eau',
    labelFr: 'eau',
    labelAr: 'ماء',
    image: 'assets/pictograms/eau.png',
    category: 'besoins',
  ),
  Pictogram(
    id: 'toilettes',
    labelFr: 'toilettes',
    labelAr: 'المرحاض',
    image: 'assets/pictograms/toilettes.png',
    category: 'besoins',
  ),
  Pictogram(
    id: 'dormir',
    labelFr: 'dormir',
    labelAr: 'نوم',
    image: 'assets/pictograms/dormir.png',
    category: 'besoins',
  ),
  Pictogram(
    id: 'jouer',
    labelFr: 'jouer',
    labelAr: 'لعب',
    image: 'assets/pictograms/jouer.png',
    category: 'besoins',
  ),
  Pictogram(
    id: 'jai_mal',
    labelFr: "j'ai mal",
    labelAr: 'أشعر بالألم',
    image: 'assets/pictograms/jai_mal.png',
    category: 'besoins',
  ),
  Pictogram(
    id: 'aide',
    labelFr: 'aide',
    labelAr: 'مساعدة',
    image: 'assets/pictograms/aide.png',
    category: 'besoins',
  ),

  // ==========================================
  // 2. REPONSES (4 pictogrammes)
  // ==========================================

  Pictogram(
    id: 'oui',
    labelFr: 'oui',
    labelAr: 'نعم',
    image: 'assets/pictograms/oui.png',
    category: 'réponses',
  ),
  Pictogram(
    id: 'non',
    labelFr: 'non',
    labelAr: 'لا',
    image: 'assets/pictograms/non.png',
    category: 'réponses',
  ),
  Pictogram(
    id: 'stop',
    labelFr: 'stop',
    labelAr: 'توقف',
    image: 'assets/pictograms/stop.png',
    category: 'réponses',
  ),
  Pictogram(
    id: 'merci',
    labelFr: 'merci',
    labelAr: 'شكرا',
    image: 'assets/pictograms/merci.png',
    category: 'réponses',
  ),

  // ==========================================
  // 3. PERSONNES (2 pictogrammes)
  // ==========================================

  Pictogram(
    id: 'maman',
    labelFr: 'maman',
    labelAr: 'أمي',
    image: 'assets/pictograms/maman.png',
    category: 'personnes',
  ),
  Pictogram(
    id: 'papa',
    labelFr: 'papa',
    labelAr: 'أبي',
    image: 'assets/pictograms/papa.png',
    category: 'personnes',
  ),

  // ==========================================
  // 4. LIEUX (2 pictogrammes)
  // ==========================================

  Pictogram(
    id: 'ecole',
    labelFr: 'école',
    labelAr: 'المدرسة',
    image: 'assets/pictograms/ecole.png',
    category: 'lieux',
  ),
  Pictogram(
    id: 'maison',
    labelFr: 'maison',
    labelAr: 'المنزل',
    image: 'assets/pictograms/maison.png',
    category: 'lieux',
  ),

  // ==========================================
  // 5. EMOTIONS (4 pictogrammes)
  // ==========================================

  Pictogram(
    id: 'content',
    labelFr: 'content',
    labelAr: 'سعيد',
    image: 'assets/pictograms/content.png',
    category: 'émotions',
  ),
  Pictogram(
    id: 'triste',
    labelFr: 'triste',
    labelAr: 'حزين',
    image: 'assets/pictograms/triste.png',
    category: 'émotions',
  ),
  Pictogram(
    id: 'en_colere',
    labelFr: 'en colère',
    labelAr: 'غاضب',
    image: 'assets/pictograms/en_colere.png',
    category: 'émotions',
  ),
  Pictogram(
    id: 'peur',
    labelFr: 'peur',
    labelAr: 'خائف',
    image: 'assets/pictograms/peur.png',
    category: 'émotions',
  ),

  // ==========================================
  // 6. ROUTINE (15 pictogrammes)
  // ==========================================

  Pictogram(
    id: 'reveil',
    labelFr: 'réveil',
    labelAr: 'الاستيقاظ',
    image: 'assets/pictograms/reveil.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'se_lever',
    labelFr: 'se lever',
    labelAr: 'النهوض من السرير',
    image: 'assets/pictograms/se_lever.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'se_laver_visage',
    labelFr: 'se laver le visage',
    labelAr: 'غسل الوجه',
    image: 'assets/pictograms/se_laver_visage.png',
    category: 'routine',
  ),
  Pictogram(
    id: 's_habiller',
    labelFr: "s'habiller",
    labelAr: 'ارتداء الملابس',
    image: 'assets/pictograms/s_habiller.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'petit_dejeuner',
    labelFr: 'petit-déjeuner',
    labelAr: 'وجبة الفطور',
    image: 'assets/pictograms/petit_dejeuner.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'se_brosser_les_dents',
    labelFr: 'se brosser les dents',
    labelAr: 'تنظيف الأسنان',
    image: 'assets/pictograms/se_brosser_les_dents.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'cartable',
    labelFr: 'cartable',
    labelAr: 'المحفظة المدرسية',
    image: 'assets/pictograms/cartable.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'chaussures',
    labelFr: 'chaussures',
    labelAr: 'الحذاء',
    image: 'assets/pictograms/chaussures.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'aller_ecole',
    labelFr: 'aller à l’école',
    labelAr: 'الذهاب إلى المدرسة',
    image: 'assets/pictograms/ecole.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'dejeuner',
    labelFr: 'déjeuner',
    labelAr: 'وجبة الغداء',
    image: 'assets/pictograms/dejeuner.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'sieste',
    labelFr: 'sieste',
    labelAr: 'القيلولة',
    image: 'assets/pictograms/sieste.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'devoirs',
    labelFr: 'devoirs',
    labelAr: 'الواجبات المدرسية',
    image: 'assets/pictograms/devoirs.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'bain',
    labelFr: 'bain',
    labelAr: 'الاستحمام',
    image: 'assets/pictograms/bain.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'pyjama',
    labelFr: 'pyjama',
    labelAr: 'ملابس النوم',
    image: 'assets/pictograms/pyjama.png',
    category: 'routine',
  ),
  Pictogram(
    id: 'aller_dormir',
    labelFr: 'aller dormir',
    labelAr: 'الذهاب إلى النوم',
    image: 'assets/pictograms/dormir.png',
    category: 'routine',
  ),
];
