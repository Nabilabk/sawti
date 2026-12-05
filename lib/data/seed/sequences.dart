import '../models/pictogram.dart';

/// Une activité de tous les jours à remettre dans l'ordre (jeu « Remets
/// dans l'ordre ») : 5 étapes, et celles gardées aux niveaux plus faciles.
class SequenceSeed {
  const SequenceSeed({
    required this.id,
    required this.labelFr,
    required this.labelAr,
    required this.three,
    required this.four,
    required this.steps,
  });

  final String id;
  final String labelFr;
  final String labelAr;

  /// Index des étapes gardées au niveau 1 (3 étapes) et 2 (4 étapes).
  final List<int> three;
  final List<int> four;

  /// Les 5 étapes, dans l'ordre.
  final List<Pictogram> steps;

  /// Les étapes du jeu pour [count] images (3, 4 ou 5), dans l'ordre.
  List<Pictogram> pick(int count) => switch (count) {
    <= 3 => [for (final i in three) steps[i]],
    4 => [for (final i in four) steps[i]],
    _ => steps,
  };
}

/// Une étape et son image ARASAAC (auteur : Sergio Palao, licence CC
/// BY-NC-SA).
Pictogram _step(String id, int arasaac, String fr, String ar) => Pictogram(
  id: 'seq_$id',
  labelFr: fr,
  labelAr: ar,
  image: 'https://static.arasaac.org/pictograms/$arasaac/${arasaac}_500.png',
  category: 'sequence',
);

/// Les activités proposées à tous les enfants.
final List<SequenceSeed> sequenceSeeds = [
  SequenceSeed(
    id: 'dents',
    labelFr: 'se brosser les dents',
    labelAr: 'تنظيف الأسنان',
    three: const [0, 2, 3],
    four: const [0, 1, 2, 3],
    steps: [
      _step('brosse', 2694, 'je prends la brosse à dents', 'آخذ فرشاة الأسنان'),
      _step('dentifrice', 30087, 'je mets le dentifrice', 'أضع معجون الأسنان'),
      _step('brosser', 31880, 'je me brosse les dents', 'أنظف أسناني'),
      _step('rincer_bouche', 30032, 'je me rince la bouche', 'أشطف فمي'),
      _step('essuyer_bouche', 37835, "je m'essuie la bouche", 'أمسح فمي'),
    ],
  ),
  SequenceSeed(
    id: 'mains',
    labelFr: 'se laver les mains',
    labelAr: 'غسل اليدين',
    three: const [0, 1, 4],
    four: const [0, 1, 3, 4],
    steps: [
      _step('robinet', 37017, "j'ouvre le robinet", 'أفتح الصنبور'),
      _step('savon', 29210, 'je mets du savon', 'أضع الصابون'),
      _step('frotter', 2443, 'je frotte mes mains', 'أفرك يديّ'),
      _step('rincer_mains', 8975, 'je rince mes mains', 'أشطف يديّ'),
      _step('secher_mains', 37049, 'je sèche mes mains', 'أجفف يديّ'),
    ],
  ),
  SequenceSeed(
    id: 'habiller',
    labelFr: "s'habiller",
    labelAr: 'ارتداء الملابس',
    three: const [0, 2, 4],
    four: const [0, 2, 3, 4],
    steps: [
      _step('culotte', 2303, 'je mets la culotte', 'ألبس السروال الداخلي'),
      _step('tee_shirt', 2309, 'je mets le tee-shirt', 'ألبس القميص'),
      _step('pantalon', 7193, 'je mets le pantalon', 'ألبس البنطال'),
      _step('chaussettes', 2298, 'je mets les chaussettes', 'ألبس الجوارب'),
      _step('chaussures', 2622, 'je mets les chaussures', 'ألبس الحذاء'),
    ],
  ),
  SequenceSeed(
    id: 'toilettes',
    labelFr: 'aller aux toilettes',
    labelAr: 'الذهاب إلى المرحاض',
    three: const [0, 1, 2],
    four: const [0, 1, 2, 4],
    steps: [
      _step('baisser', 10143, 'je baisse le pantalon', 'أنزل البنطال'),
      _step('toilettes', 2430, 'je vais aux toilettes', 'أجلس على المرحاض'),
      _step('remonter', 31666, 'je remonte le pantalon', 'أرفع البنطال'),
      _step('chasse', 36601, "je tire la chasse d'eau", 'أسحب السيفون'),
      _step('laver_mains', 8975, 'je me lave les mains', 'أغسل يديّ'),
    ],
  ),
  SequenceSeed(
    id: 'tartine',
    labelFr: 'faire une tartine',
    labelAr: 'تحضير شريحة خبز',
    three: const [0, 2, 3],
    four: const [0, 1, 2, 3],
    steps: [
      _step('pain', 2865, 'je prends le pain', 'آخذ الخبز'),
      _step('beurre', 2461, 'je prends le beurre', 'آخذ الزبدة'),
      _step('tartiner', 7292, 'je tartine', 'أدهن الخبز'),
      _step('manger', 6456, 'je mange', 'آكل'),
      _step('essuyer_bouche', 37835, "je m'essuie la bouche", 'أمسح فمي'),
    ],
  ),
];

/// Toutes les images (en ligne) du jeu, à garder en cache sur l'appareil.
List<String> get sequenceNetworkImages => [
  for (final seed in sequenceSeeds)
    for (final step in seed.steps) step.image,
];
