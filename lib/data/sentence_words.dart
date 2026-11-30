import 'models/pictogram.dart';
import 'pictograms_data.dart';

// Pictogrammes pour construire des phrases dans « Parler ».
//
// Ils sont fournis par l'app (comme les histoires modèles) : disponibles
// pour tous les enfants, même ceux créés avant, et sans Internet pour les
// images en `assets/`. Les images ARASAAC (auteur : Sergio Palao, licence
// CC BY-NC-SA) sont mises en cache par `PictogramImage`.
//
// Les mots sont des données, comme les libellés des pictogrammes de base.
// Leur grammaire (conjugaison, articles) est dans `sentence_grammar.dart`.

/// Catégories ajoutées au tableau de « Parler ».
const String sentenceCategoryWords = 'mots';
const String sentenceCategoryActions = 'actions';
const String sentenceCategoryFood = 'aliments';
const String sentenceCategoryActivities = 'activités';
const String sentenceCategoryLinks = 'liaisons';

/// Les catégories où le parent peut ranger un pictogramme.
const List<String> addableCategories = [
  ...pictogramCategories,
  sentenceCategoryActions,
  sentenceCategoryFood,
  sentenceCategoryActivities,
];

/// Début de l'id des actions de l'app à l'infinitif.
const String infinitivePrefix = 'action_';

/// Rôles d'un pictogramme dans une phrase.
const String roleSubject = 'sujet';
const String roleVerb = 'verbe';
const String roleObject = 'objet';
const String rolePlace = 'lieu';
const String roleAdjective = 'adjectif';
const String roleWord = 'mot';

/// Mot de liaison : dans, avec, pour, et, ou, mais, parce que.
const String roleLink = 'liaison';

Pictogram _word(
  String id,
  String fr,
  String ar,
  Object image,
  String category,
  String role,
) {
  return Pictogram(
    id: id,
    labelFr: fr,
    labelAr: ar,
    image: image is int
        ? 'https://static.arasaac.org/pictograms/$image/${image}_500.png'
        : 'assets/pictograms/$image.webp',
    category: category,
    role: role,
  );
}

/// Les 15 « mots de base », puis les autres pronoms, personnes, actions,
/// liaisons, aliments, activités, lieux et états.
final List<Pictogram> sentenceWords = [
  // Les 15 mots de base
  for (final (id, fr, ar, image, role)
      in <(String, String, String, Object, String)>[
        ('mot_je', 'je', 'أنا', 6632, roleSubject),
        ('mot_tu', 'tu', 'أنت', 6625, roleSubject),
        ('mot_veux', 'veux', 'أريد', 5441, roleVerb),
        ('mot_ne_veux_pas', 'ne veux pas', 'لا أريد', 6156, roleVerb),
        ('mot_aime', 'aime', 'أحب', 37721, roleVerb),
        ('mot_mange', 'mange', 'آكل', 6456, roleVerb),
        ('mot_bois', 'bois', 'أشرب', 6061, roleVerb),
        ('mot_vais', 'vais', 'أذهب', 8142, roleVerb),
        ('mot_joue', 'joue', 'ألعب', 23392, roleVerb),
        ('mot_donne', 'donne-moi', 'أعطني', 28431, roleWord),
        ('mot_aide_moi', 'aide-moi', 'ساعدني', 'aide', roleWord),
        ('mot_encore', 'encore', 'المزيد من', 37163, roleWord),
        ('mot_fini', 'fini', 'انتهيت', 28429, roleWord),
        ('mot_oui', 'oui', 'نعم', 'oui', roleWord),
        ('mot_non', 'non', 'لا', 'non', roleWord),
      ])
    _word(id, fr, ar, image, sentenceCategoryWords, role),

  // Qui ? Les autres pronoms et des personnes
  for (final (id, fr, ar, image) in const [
    ('mot_il', 'il', 'هو', 6481),
    ('mot_elle', 'elle', 'هي', 7028),
    ('mot_nous', 'nous', 'نحن', 7185),
    ('mot_vous', 'vous', 'أنتم', 7304),
    ('mot_ils', 'ils', 'هم', 7032),
    ('mot_elles', 'elles', 'هن', 7030),
    ('qui_mamie', 'mamie', 'جدتي', 23710),
    ('qui_papi', 'papi', 'جدي', 23718),
    ('qui_frere', 'mon frère', 'أخي', 2423),
    ('qui_soeur', 'ma sœur', 'أختي', 2422),
    ('qui_ami', 'mon ami', 'صديقي', 25790),
    ('qui_maitresse', 'la maîtresse', 'المعلمة', 2456),
    ('qui_medecin', 'le médecin', 'الطبيب', 6561),
  ])
    _word(id, fr, ar, image, 'personnes', roleSubject),

  // Actions
  for (final (id, fr, ar, image) in const [
    ('mot_peux', 'peux', 'أستطيع', 11750),
    ('mot_dors', 'dors', 'أنام', 6479),
    ('mot_regarde', 'regarde', 'أشاهد', 6564),
    ('mot_lis', 'lis', 'أقرأ', 7141),
    ('mot_dessine', 'dessine', 'أرسم', 8088),
    ('mot_suis', 'suis', 'أكون', 36480),
    ('mot_ai', 'ai', 'أشعر', 32761),
  ])
    _word(id, fr, ar, image, sentenceCategoryActions, roleVerb),

  // Actions à l'infinitif (en arabe, le nom de l'action) : étapes de
  // routine, « je veux courir ».
  for (final (id, fr, ar, image) in const [
    ('courir', 'courir', 'الجري', 6465),
    ('marcher', 'marcher', 'المشي', 6044),
    ('sauter', 'sauter', 'القفز', 6607),
    ('nager', 'nager', 'السباحة', 6568),
    ('velo', 'faire du vélo', 'ركوب الدراجة', 5517),
    ('danser', 'danser', 'الرقص', 35747),
    ('chanter', 'chanter', 'الغناء', 6960),
    ('ecrire', 'écrire', 'الكتابة', 2380),
    ('peindre', 'peindre', 'التلوين', 2348),
    ('ecouter', 'écouter', 'الاستماع', 6572),
    ('cuisiner', 'cuisiner', 'الطبخ', 2342),
    ('ranger', 'ranger', 'الترتيب', 2872),
  ])
    _word(
      '$infinitivePrefix$id',
      fr,
      ar,
      image,
      sentenceCategoryActions,
      roleVerb,
    ),

  // Mots de liaison
  for (final (id, fr, ar, image) in const [
    ('lien_dans', 'dans', 'في', 7034),
    ('lien_avec', 'avec', 'مع', 7064),
    ('lien_pour', 'pour', 'من أجل', 7194),
    ('lien_et', 'et', 'و', 11399),
    ('lien_ou', 'ou', 'أو', 11317),
    ('lien_mais', 'mais', 'لكن', 11377),
    ('lien_parce_que', 'parce que', 'لأن', 11348),
  ])
    _word(id, fr, ar, image, sentenceCategoryLinks, roleLink),

  // Aliments et boissons
  for (final (id, fr, ar, image) in const [
    ('aliment_pomme', 'pomme', 'تفاحة', 2462),
    ('aliment_banane', 'banane', 'موزة', 2530),
    ('aliment_orange', 'orange', 'برتقالة', 2483),
    ('aliment_pain', 'pain', 'خبز', 2494),
    ('aliment_riz', 'riz', 'أرز', 36169),
    ('aliment_poulet', 'poulet', 'دجاج', 4952),
    ('aliment_fromage', 'fromage', 'جبن', 2541),
    ('aliment_yaourt', 'yaourt', 'ياغورت', 2618),
    ('aliment_biscuit', 'biscuit', 'بسكويت', 8312),
    ('aliment_gateau', 'gâteau', 'كعكة', 2502),
    ('aliment_gouter', 'goûter', 'وجبة خفيفة', 4695),
    ('aliment_lait', 'lait', 'حليب', 2445),
    ('aliment_jus', 'jus', 'عصير', 11461),
    ('aliment_the', 'thé', 'شاي', 29802),
  ])
    _word(id, fr, ar, image, sentenceCategoryFood, roleObject),

  // Activités (aussi pour « D'abord / Ensuite » et « Je choisis »)
  for (final (id, fr, ar, image) in const [
    ('activite_ballon', 'ballon', 'كرة', 3241),
    ('activite_tablette', 'tablette', 'جهاز لوحي', 29151),
    ('activite_puzzle', 'puzzle', 'أحجية', 2540),
    ('activite_poupee', 'poupée', 'دمية', 2482),
    ('activite_cubes', 'cubes', 'مكعبات', 4930),
    ('activite_livre', 'livre', 'كتاب', 25191),
    ('activite_tele', 'télé', 'التلفاز', 25498),
    ('activite_dessiner', 'dessiner', 'الرسم', 8088),
    ('activite_devoirs', 'devoirs', 'الواجبات', 11228),
  ])
    _word(
      id,
      fr,
      ar,
      image,
      sentenceCategoryActivities,
      id == 'activite_dessiner' ? roleVerb : roleObject,
    ),

  // Lieux
  for (final (id, fr, ar, image) in const [
    ('activite_parc', 'parc', 'المنتزه', 2859),
    ('activite_voiture', 'voiture', 'السيارة', 2339),
    ('lieu_classe', 'classe', 'القسم', 9815),
    ('lieu_chambre', 'chambre', 'الغرفة', 5988),
    ('lieu_cuisine', 'cuisine', 'المطبخ', 10752),
    ('lieu_jardin', 'jardin', 'الحديقة', 2434),
    ('lieu_magasin', 'magasin', 'المتجر', 9116),
    ('lieu_piscine', 'piscine', 'المسبح', 30516),
    ('lieu_plage', 'plage', 'الشاطئ', 30518),
    ('lieu_hopital', 'hôpital', 'المستشفى', 36205),
    ('lieu_mosquee', 'mosquée', 'المسجد', 24177),
  ])
    _word(id, fr, ar, image, 'lieux', rolePlace),

  // Ce que je ressens
  for (final (id, fr, ar, image) in <(String, String, String, Object)>[
    ('etat_fatigue', 'fatigué', 'متعب', 35537),
    ('etat_malade', 'malade', 'مريض', 3308),
    ('etat_faim', 'faim', 'الجوع', 35559),
    ('etat_soif', 'soif', 'العطش', 7273),
    ('etat_mal', 'mal', 'الألم', 'jai_mal'),
  ])
    _word(id, fr, ar, image, 'émotions', roleAdjective),
];

/// Rôle des pictogrammes de base (qui ne l'ont pas dans Firestore).
const Map<String, String> _baseRoles = {
  'manger': roleVerb,
  'boire': roleVerb,
  'dormir': roleVerb,
  'jouer': roleVerb,
  'jai_mal': roleWord,
  'aide': roleWord,
  'eau': roleObject,
  'toilettes': rolePlace,
};

/// Rôle par défaut selon la catégorie (pictogrammes ajoutés par le parent).
const Map<String, String> _roleByCategory = {
  'personnes': roleSubject,
  'lieux': rolePlace,
  'émotions': roleAdjective,
  'réponses': roleWord,
  sentenceCategoryActions: roleVerb,
  sentenceCategoryFood: roleObject,
  sentenceCategoryActivities: roleObject,
};

/// Le rôle de [pictogram] dans une phrase (couleur de son contour).
String sentenceRoleOf(Pictogram pictogram) {
  if (pictogram.role.isNotEmpty) return pictogram.role;
  return _baseRoles[pictogram.id] ??
      _roleByCategory[pictogram.category] ??
      roleObject;
}

/// Les pictogrammes de l'enfant, complétés par ceux de l'app : un
/// pictogramme de l'enfant garde la priorité (il peut avoir la voix du
/// parent).
List<Pictogram> withSentenceWords(List<Pictogram> childPictograms) {
  final ids = {for (final p in childPictograms) p.id};
  return [
    ...childPictograms,
    for (final word in sentenceWords)
      if (!ids.contains(word.id)) word,
  ];
}
