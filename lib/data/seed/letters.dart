/// Une lettre de l'alphabet : son nom (dit par la voix), un mot qui
/// commence par elle en français ou en arabe, et son pictogramme ARASAAC
/// (auteur : Sergio Palao, licence CC BY-NC-SA).
class LetterSeed {
  const LetterSeed({
    required this.letter,
    required this.name,
    required this.wordFr,
    required this.wordAr,
    required this.arasaac,
    this.joinsNext = true,
  });

  /// La lettre elle-même, en majuscule en français : c'est aussi son
  /// identifiant dans les progrès.
  final String letter;

  /// Le nom écrit comme il se prononce (« bé », « باء »).
  final String name;

  final String wordFr;
  final String wordAr;
  final int arasaac;

  /// Arabe : s'attache à la lettre suivante (faux pour ا د ذ ر ز و).
  final bool joinsNext;

  String get image =>
      'https://static.arasaac.org/pictograms/$arasaac/${arasaac}_500.png';

  /// Le mot qui commence par cette lettre, dans la langue de l'alphabet.
  String word(String language) => language == 'ar' ? wordAr : wordFr;

  /// Ce qui est affiché en grand : « A a » en français, « ب » en arabe.
  String display(String language) =>
      language == 'ar' ? letter : '$letter ${letter.toLowerCase()}';

  /// Les 4 formes d'une lettre arabe : isolée, début, milieu, fin. Le trait
  /// de liaison (ـ) montre de quel côté elle s'attache.
  ({String isolated, String initial, String medial, String end})
  get arabicForms => (
    isolated: letter,
    initial: joinsNext ? '$letterـ' : letter,
    medial: joinsNext ? 'ـ$letterـ' : 'ـ$letter',
    end: 'ـ$letter',
  );
}

/// L'alphabet de l'enfant : 26 lettres en français, 28 en arabe.
List<LetterSeed> lettersOf(String language) =>
    language == 'ar' ? arabicLetters : frenchLetters;

const List<LetterSeed> frenchLetters = [
  LetterSeed(
    letter: 'A',
    name: 'a',
    wordFr: 'avion',
    wordAr: 'طائرة',
    arasaac: 2264,
  ),
  LetterSeed(
    letter: 'B',
    name: 'bé',
    wordFr: 'ballon',
    wordAr: 'كرة',
    arasaac: 3241,
  ),
  LetterSeed(
    letter: 'C',
    name: 'cé',
    wordFr: 'chat',
    wordAr: 'قطة',
    arasaac: 7114,
  ),
  LetterSeed(
    letter: 'D',
    name: 'dé',
    wordFr: 'dauphin',
    wordAr: 'دلفين',
    arasaac: 2732,
  ),
  LetterSeed(
    letter: 'E',
    name: 'e',
    wordFr: 'escargot',
    wordAr: 'حلزون',
    arasaac: 8061,
  ),
  LetterSeed(
    letter: 'F',
    name: 'effe',
    wordFr: 'fleur',
    wordAr: 'زهرة',
    arasaac: 7104,
  ),
  LetterSeed(
    letter: 'G',
    name: 'gé',
    wordFr: 'gâteau',
    wordAr: 'كعكة',
    arasaac: 2502,
  ),
  LetterSeed(
    letter: 'H',
    name: 'hache',
    wordFr: 'hibou',
    wordAr: 'بومة',
    arasaac: 2671,
  ),
  LetterSeed(
    letter: 'I',
    name: 'i',
    wordFr: 'igloo',
    wordAr: 'كوخ ثلجي',
    arasaac: 8137,
  ),
  LetterSeed(
    letter: 'J',
    name: 'ji',
    wordFr: 'jupe',
    wordAr: 'تنورة',
    arasaac: 2391,
  ),
  LetterSeed(
    letter: 'K',
    name: 'ka',
    wordFr: 'kangourou',
    wordAr: 'كنغر',
    arasaac: 2313,
  ),
  LetterSeed(
    letter: 'L',
    name: 'elle',
    wordFr: 'lune',
    wordAr: 'قمر',
    arasaac: 2933,
  ),
  LetterSeed(
    letter: 'M',
    name: 'emme',
    wordFr: 'maison',
    wordAr: 'منزل',
    arasaac: 6964,
  ),
  LetterSeed(
    letter: 'N',
    name: 'enne',
    wordFr: 'nuage',
    wordAr: 'سحابة',
    arasaac: 2883,
  ),
  LetterSeed(
    letter: 'O',
    name: 'o',
    wordFr: 'orange',
    wordAr: 'برتقالة',
    arasaac: 2483,
  ),
  LetterSeed(
    letter: 'P',
    name: 'pé',
    wordFr: 'pomme',
    wordAr: 'تفاحة',
    arasaac: 2462,
  ),
  LetterSeed(
    letter: 'Q',
    name: 'ku',
    wordFr: 'quille',
    wordAr: 'قارورة بولينغ',
    arasaac: 8297,
  ),
  LetterSeed(
    letter: 'R',
    name: 'erre',
    wordFr: 'robot',
    wordAr: 'روبوت',
    arasaac: 6208,
  ),
  LetterSeed(
    letter: 'S',
    name: 'esse',
    wordFr: 'soleil',
    wordAr: 'شمس',
    arasaac: 7252,
  ),
  LetterSeed(
    letter: 'T',
    name: 'té',
    wordFr: 'tortue',
    wordAr: 'سلحفاة',
    arasaac: 26503,
  ),
  LetterSeed(
    letter: 'U',
    name: 'u',
    wordFr: 'usine',
    wordAr: 'مصنع',
    arasaac: 24507,
  ),
  LetterSeed(
    letter: 'V',
    name: 'vé',
    wordFr: 'voiture',
    wordAr: 'سيارة',
    arasaac: 2339,
  ),
  LetterSeed(
    letter: 'W',
    name: 'double vé',
    wordFr: 'wagon',
    wordAr: 'عربة',
    arasaac: 8712,
  ),
  LetterSeed(
    letter: 'X',
    name: 'ixe',
    wordFr: 'xylophone',
    wordAr: 'إكسيليفون',
    arasaac: 2616,
  ),
  LetterSeed(
    letter: 'Y',
    name: 'i grec',
    wordFr: 'yaourt',
    wordAr: 'زبادي',
    arasaac: 2618,
  ),
  LetterSeed(
    letter: 'Z',
    name: 'zède',
    wordFr: 'zèbre',
    wordAr: 'حمار وحشي',
    arasaac: 2324,
  ),
];

const List<LetterSeed> arabicLetters = [
  LetterSeed(
    letter: 'أ',
    name: 'ألف',
    wordFr: 'lion',
    wordAr: 'أسد',
    arasaac: 25187,
    joinsNext: false,
  ),
  LetterSeed(
    letter: 'ب',
    name: 'باء',
    wordFr: 'porte',
    wordAr: 'باب',
    arasaac: 3244,
  ),
  LetterSeed(
    letter: 'ت',
    name: 'تاء',
    wordFr: 'pomme',
    wordAr: 'تفاحة',
    arasaac: 2462,
  ),
  LetterSeed(
    letter: 'ث',
    name: 'ثاء',
    wordFr: 'renard',
    wordAr: 'ثعلب',
    arasaac: 2623,
  ),
  LetterSeed(
    letter: 'ج',
    name: 'جيم',
    wordFr: 'chameau',
    wordAr: 'جمل',
    arasaac: 8522,
  ),
  LetterSeed(
    letter: 'ح',
    name: 'حاء',
    wordFr: 'cheval',
    wordAr: 'حصان',
    arasaac: 2294,
  ),
  LetterSeed(
    letter: 'خ',
    name: 'خاء',
    wordFr: 'mouton',
    wordAr: 'خروف',
    arasaac: 2489,
  ),
  LetterSeed(
    letter: 'د',
    name: 'دال',
    wordFr: 'ours',
    wordAr: 'دب',
    arasaac: 2488,
    joinsNext: false,
  ),
  LetterSeed(
    letter: 'ذ',
    name: 'ذال',
    wordFr: 'loup',
    wordAr: 'ذئب',
    arasaac: 5892,
    joinsNext: false,
  ),
  LetterSeed(
    letter: 'ر',
    name: 'راء',
    wordFr: 'grenade',
    wordAr: 'رمان',
    arasaac: 8594,
    joinsNext: false,
  ),
  LetterSeed(
    letter: 'ز',
    name: 'زاي',
    wordFr: 'girafe',
    wordAr: 'زرافة',
    arasaac: 2437,
    joinsNext: false,
  ),
  LetterSeed(
    letter: 'س',
    name: 'سين',
    wordFr: 'poisson',
    wordAr: 'سمكة',
    arasaac: 2520,
  ),
  LetterSeed(
    letter: 'ش',
    name: 'شين',
    wordFr: 'soleil',
    wordAr: 'شمس',
    arasaac: 7252,
  ),
  LetterSeed(
    letter: 'ص',
    name: 'صاد',
    wordFr: 'fusée',
    wordAr: 'صاروخ',
    arasaac: 2344,
  ),
  LetterSeed(
    letter: 'ض',
    name: 'ضاد',
    wordFr: 'grenouille',
    wordAr: 'ضفدع',
    arasaac: 28473,
  ),
  LetterSeed(
    letter: 'ط',
    name: 'طاء',
    wordFr: 'avion',
    wordAr: 'طائرة',
    arasaac: 2264,
  ),
  LetterSeed(
    letter: 'ظ',
    name: 'ظاء',
    wordFr: 'enveloppe',
    wordAr: 'ظرف',
    arasaac: 10325,
  ),
  LetterSeed(
    letter: 'ع',
    name: 'عين',
    wordFr: 'raisin',
    wordAr: 'عنب',
    arasaac: 3247,
  ),
  LetterSeed(
    letter: 'غ',
    name: 'غين',
    wordFr: 'gazelle',
    wordAr: 'غزال',
    arasaac: 17241,
  ),
  LetterSeed(
    letter: 'ف',
    name: 'فاء',
    wordFr: 'éléphant',
    wordAr: 'فيل',
    arasaac: 2372,
  ),
  LetterSeed(
    letter: 'ق',
    name: 'قاف',
    wordFr: 'lune',
    wordAr: 'قمر',
    arasaac: 2933,
  ),
  LetterSeed(
    letter: 'ك',
    name: 'كاف',
    wordFr: 'chien',
    wordAr: 'كلب',
    arasaac: 7202,
  ),
  LetterSeed(
    letter: 'ل',
    name: 'لام',
    wordFr: 'citron',
    wordAr: 'ليمون',
    arasaac: 3022,
  ),
  LetterSeed(
    letter: 'م',
    name: 'ميم',
    wordFr: 'clé',
    wordAr: 'مفتاح',
    arasaac: 8153,
  ),
  LetterSeed(
    letter: 'ن',
    name: 'نون',
    wordFr: 'abeille',
    wordAr: 'نحلة',
    arasaac: 24823,
  ),
  LetterSeed(
    letter: 'ه',
    name: 'هاء',
    wordFr: 'téléphone',
    wordAr: 'هاتف',
    arasaac: 26479,
  ),
  LetterSeed(
    letter: 'و',
    name: 'واو',
    wordFr: 'rose',
    wordAr: 'وردة',
    arasaac: 3151,
    joinsNext: false,
  ),
  LetterSeed(
    letter: 'ي',
    name: 'ياء',
    wordFr: 'main',
    wordAr: 'يد',
    arasaac: 2928,
  ),
];

/// Les lettres qui se ressemblent : évitées au niveau 1 des jeux,
/// proposées ensemble au niveau 3.
const List<String> similarLetters = [
  'BDPQ', 'MNW', 'UVW', 'EF', 'ILT', 'CGOQ', 'KX', 'VY', 'PR', //
  'بتثني', 'جحخ', 'دذ', 'رز', 'سش', 'صض', 'طظ', 'عغ', 'فق', 'أل', 'كل',
];

/// Vrai si [a] et [b] se ressemblent.
bool areSimilarLetters(String a, String b) =>
    similarLetters.any((group) => group.contains(a) && group.contains(b));

/// La lettre par laquelle [word] commence (« école » → E, « إبرة » → أ),
/// ou `null` si ce n'est pas un mot seul qui commence par une lettre de
/// l'alphabet (« j'ai mal », « المدرسة » avec son article).
String? firstLetterOf(String word, String language) {
  final text = word.trim();
  if (text.isEmpty || text.contains(' ') || text.contains("'")) return null;
  if (text.contains('’')) return null;
  var first = text[0];
  if (language == 'ar') {
    if (text.startsWith('ال')) return null;
    if (first == 'ا' || first == 'إ' || first == 'آ') first = 'أ';
  } else {
    first = switch (first.toUpperCase()) {
      'À' || 'Â' => 'A',
      'É' || 'È' || 'Ê' || 'Ë' => 'E',
      'Î' || 'Ï' => 'I',
      'Ô' => 'O',
      'Ù' || 'Û' => 'U',
      'Ç' => 'C',
      final other => other,
    };
  }
  return lettersOf(language).any((l) => l.letter == first) ? first : null;
}
