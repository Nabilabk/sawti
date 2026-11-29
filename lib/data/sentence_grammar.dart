import 'models/pictogram.dart';
import 'sentence_words.dart';

// La petite grammaire de « Parler » : elle guide l'enfant mot après mot
// (qui ? → action → complément → liaison) et écrit une phrase correcte en
// français et en arabe (conjugaison, articles, « j' », « au », « لأنني »).
//
// Elle est tolérante : un pictogramme du parent qu'elle ne connaît pas est
// rangé selon sa catégorie, et un ordre inattendu (phrase réordonnée) donne
// quand même un texte.

/// Nature d'un mot pour la grammaire.
enum WordKind {
  pronoun,
  person,
  verb,
  food,
  drink,
  game,
  place,
  adjective,
  feeling,
  thing,
  quick,
  link,
}

/// Comment un nom s'écrit après le mot qui le commande.
enum _Case { indefinite, definite, to, inside, accompany }

class _Verb {
  const _Verb(
    this.infinitive,
    this.fr,
    this.ar, {
    this.complements = const {},
    this.nounCase = _Case.indefinite,
    this.thenInfinitive = false,
    this.needsMore = false,
    this.action = true,
    this.negative = false,
    this.arabicTo = '',
    this.only,
    this.custom = false,
  });

  /// Verbe ajouté par le parent : on ne connaît pas sa conjugaison, il
  /// s'emploie à l'infinitif (« je veux courir » / « أريد الجري »).
  final bool custom;

  final String infinitive;

  /// je, tu, il/elle, nous, vous, ils/elles.
  final List<String> fr;

  /// أنا، أنت، هو، هي، نحن، أنتم، هم، هن.
  final List<String> ar;

  /// Ce qui peut suivre.
  final Set<WordKind> complements;
  final _Case nounCase;

  /// Peut être suivi d'une autre action : « je veux manger ».
  final bool thenInfinitive;

  /// Ne veut rien dire seul : « je veux… ».
  final bool needsMore;

  /// Une vraie action : « je peux manger », « pour manger ».
  final bool action;
  final bool negative;

  /// Préposition arabe du complément : « ألعب بالكرة », « أذهب إلى ».
  final String arabicTo;

  /// Compléments possibles, quand la nature ne suffit pas (lire → livre).
  final Set<String>? only;
}

const Set<WordKind> _things = {WordKind.game, WordKind.thing};

const Map<String, _Verb> _verbs = {
  'mot_veux': _Verb(
    'vouloir',
    ['veux', 'veux', 'veut', 'voulons', 'voulez', 'veulent'],
    ['أريد', 'تريد', 'يريد', 'تريد', 'نريد', 'تريدون', 'يريدون', 'يردن'],
    complements: {WordKind.food, WordKind.drink, ..._things},
    thenInfinitive: true,
    needsMore: true,
    action: false,
  ),
  'mot_ne_veux_pas': _Verb(
    'ne pas vouloir',
    [
      'ne veux pas',
      'ne veux pas',
      'ne veut pas',
      'ne voulons pas',
      'ne voulez pas',
      'ne veulent pas',
    ],
    [
      'لا أريد',
      'لا تريد',
      'لا يريد',
      'لا تريد',
      'لا نريد',
      'لا تريدون',
      'لا يريدون',
      'لا يردن',
    ],
    complements: {WordKind.food, WordKind.drink, ..._things},
    thenInfinitive: true,
    needsMore: true,
    action: false,
    negative: true,
  ),
  'mot_aime': _Verb(
    'aimer',
    ['aime', 'aimes', 'aime', 'aimons', 'aimez', 'aiment'],
    ['أحب', 'تحب', 'يحب', 'تحب', 'نحب', 'تحبون', 'يحبون', 'يحببن'],
    complements: {
      WordKind.person,
      WordKind.food,
      WordKind.drink,
      WordKind.place,
      ..._things,
    },
    nounCase: _Case.definite,
    thenInfinitive: true,
    needsMore: true,
    action: false,
  ),
  'mot_peux': _Verb(
    'pouvoir',
    ['peux', 'peux', 'peut', 'pouvons', 'pouvez', 'peuvent'],
    [
      'أستطيع',
      'تستطيع',
      'يستطيع',
      'تستطيع',
      'نستطيع',
      'تستطيعون',
      'يستطيعون',
      'يستطعن',
    ],
    thenInfinitive: true,
    needsMore: true,
    action: false,
  ),
  'mot_mange': _Verb(
    'manger',
    ['mange', 'manges', 'mange', 'mangeons', 'mangez', 'mangent'],
    ['آكل', 'تأكل', 'يأكل', 'تأكل', 'نأكل', 'تأكلون', 'يأكلون', 'يأكلن'],
    complements: {WordKind.food},
  ),
  'mot_bois': _Verb(
    'boire',
    ['bois', 'bois', 'boit', 'buvons', 'buvez', 'boivent'],
    ['أشرب', 'تشرب', 'يشرب', 'تشرب', 'نشرب', 'تشربون', 'يشربون', 'يشربن'],
    complements: {WordKind.drink},
  ),
  'mot_vais': _Verb(
    'aller',
    ['vais', 'vas', 'va', 'allons', 'allez', 'vont'],
    ['أذهب', 'تذهب', 'يذهب', 'تذهب', 'نذهب', 'تذهبون', 'يذهبون', 'يذهبن'],
    complements: {WordKind.place},
    nounCase: _Case.to,
    thenInfinitive: true,
    needsMore: true,
    arabicTo: 'إلى ',
  ),
  'mot_joue': _Verb(
    'jouer',
    ['joue', 'joues', 'joue', 'jouons', 'jouez', 'jouent'],
    ['ألعب', 'تلعب', 'يلعب', 'تلعب', 'نلعب', 'تلعبون', 'يلعبون', 'يلعبن'],
    complements: {WordKind.game},
    nounCase: _Case.to,
    arabicTo: 'ب',
  ),
  'mot_dors': _Verb(
    'dormir',
    ['dors', 'dors', 'dort', 'dormons', 'dormez', 'dorment'],
    ['أنام', 'تنام', 'ينام', 'تنام', 'ننام', 'تنامون', 'ينامون', 'ينمن'],
  ),
  'mot_regarde': _Verb(
    'regarder',
    ['regarde', 'regardes', 'regarde', 'regardons', 'regardez', 'regardent'],
    [
      'أشاهد',
      'تشاهد',
      'يشاهد',
      'تشاهد',
      'نشاهد',
      'تشاهدون',
      'يشاهدون',
      'يشاهدن',
    ],
    complements: {WordKind.game, WordKind.thing},
    nounCase: _Case.definite,
    needsMore: true,
    only: {'activite_tele', 'activite_tablette', 'activite_livre'},
  ),
  'mot_lis': _Verb(
    'lire',
    ['lis', 'lis', 'lit', 'lisons', 'lisez', 'lisent'],
    ['أقرأ', 'تقرأ', 'يقرأ', 'تقرأ', 'نقرأ', 'تقرؤون', 'يقرؤون', 'يقرأن'],
    complements: {WordKind.thing},
    only: {'activite_livre'},
  ),
  'mot_dessine': _Verb(
    'dessiner',
    ['dessine', 'dessines', 'dessine', 'dessinons', 'dessinez', 'dessinent'],
    ['أرسم', 'ترسم', 'يرسم', 'ترسم', 'نرسم', 'ترسمون', 'يرسمون', 'يرسمن'],
  ),
  // En arabe, « être » ne s'écrit pas : « أنا سعيد ».
  'mot_suis': _Verb(
    'être',
    ['suis', 'es', 'est', 'sommes', 'êtes', 'sont'],
    ['', '', '', '', '', '', '', ''],
    complements: {WordKind.adjective},
    needsMore: true,
    action: false,
  ),
  // « j'ai faim » → « أشعر بالجوع ».
  'mot_ai': _Verb(
    'avoir',
    ['ai', 'as', 'a', 'avons', 'avez', 'ont'],
    ['أشعر', 'تشعر', 'يشعر', 'تشعر', 'نشعر', 'تشعرون', 'يشعرون', 'يشعرن'],
    complements: {WordKind.feeling},
    needsMore: true,
    action: false,
    arabicTo: 'ب',
  ),
};

/// Pictogrammes de base qui sont une de ces actions, à l'infinitif : ils
/// gardent la voix enregistrée par le parent.
const Map<String, String> _verbAliases = {
  'manger': 'mot_mange',
  'boire': 'mot_bois',
  'jouer': 'mot_joue',
  'dormir': 'mot_dors',
  'activite_dessiner': 'mot_dessine',
};

_Verb? _verbOf(Pictogram p) {
  final known = _verbs[_verbAliases[p.id] ?? p.id];
  if (known != null || p.category != sentenceCategoryActions) return known;
  // Le parent a ajouté un verbe : s'il est déjà connu (« manger »), il se
  // conjugue comme lui.
  final label = p.labelFr.trim().toLowerCase();
  for (final verb in _verbs.values) {
    if (verb.action && verb.infinitive == label) return verb;
  }
  return _Verb(
    p.labelFr,
    List.filled(6, p.labelFr),
    List.filled(8, p.labelAr),
    custom: true,
  );
}

/// Une personne : (français 0-5, arabe 0-7, féminin, tonique, suffixe AR).
class _Pronoun {
  const _Pronoun(this.fr, this.ar, this.tonic, this.suffix, this.female);

  final int fr;
  final int ar;

  /// « avec moi », « pour toi ».
  final String tonic;

  /// معي، لي، لأنني : la terminaison qui se colle en arabe.
  final String suffix;
  final bool female;
}

const Map<String, _Pronoun> _pronouns = {
  'mot_je': _Pronoun(0, 0, 'moi', 'ي', false),
  'mot_tu': _Pronoun(1, 1, 'toi', 'ك', false),
  'mot_il': _Pronoun(2, 2, 'lui', 'ه', false),
  'mot_elle': _Pronoun(2, 3, 'elle', 'ها', true),
  'mot_nous': _Pronoun(3, 4, 'nous', 'نا', false),
  'mot_vous': _Pronoun(4, 5, 'vous', 'كم', false),
  'mot_ils': _Pronoun(5, 6, 'eux', 'هم', false),
  'mot_elles': _Pronoun(5, 7, 'elles', 'هن', true),
};

const Set<String> _femaleIds = {
  'maman',
  'qui_mamie',
  'qui_soeur',
  'qui_maitresse',
};

const Set<String> _femaleArabic = {'أمي', 'جدتي', 'أختي', 'خالتي', 'عمتي'};

bool _isFemale(Pictogram p) =>
    _femaleIds.contains(p.id) ||
    _femaleArabic.contains(p.labelAr) ||
    p.labelAr.endsWith('ة');

/// Un nom : (article indéfini, article défini, arabe indéfini, arabe
/// défini).
const Map<String, (String, String, String, String)> _nouns = {
  'aliment_pomme': ('une', 'la', 'تفاحة', 'التفاح'),
  'aliment_banane': ('une', 'la', 'موزة', 'الموز'),
  'aliment_orange': ('une', "l'", 'برتقالة', 'البرتقال'),
  'aliment_pain': ('du', 'le', 'خبزا', 'الخبز'),
  'aliment_riz': ('du', 'le', 'أرزا', 'الأرز'),
  'aliment_poulet': ('du', 'le', 'دجاجا', 'الدجاج'),
  'aliment_fromage': ('du', 'le', 'جبنا', 'الجبن'),
  'aliment_yaourt': ('un', 'le', 'ياغورت', 'الياغورت'),
  'aliment_biscuit': ('un', 'le', 'بسكويتا', 'البسكويت'),
  'aliment_gateau': ('un', 'le', 'كعكة', 'الكعك'),
  'aliment_gouter': ('un', 'le', 'وجبة خفيفة', 'الوجبة الخفيفة'),
  'aliment_lait': ('du', 'le', 'حليبا', 'الحليب'),
  'aliment_jus': ('du', 'le', 'عصيرا', 'العصير'),
  'aliment_the': ('du', 'le', 'شايا', 'الشاي'),
  'eau': ("de l'", "l'", 'ماء', 'الماء'),
  'activite_ballon': ('un', 'le', 'كرة', 'الكرة'),
  'activite_tablette': ('la', 'la', 'الجهاز اللوحي', 'الجهاز اللوحي'),
  'activite_puzzle': ('un', 'le', 'أحجية', 'الأحجية'),
  'activite_poupee': ('une', 'la', 'دمية', 'الدمية'),
  'activite_cubes': ('des', 'les', 'مكعبات', 'المكعبات'),
  'activite_livre': ('un', 'le', 'كتابا', 'الكتاب'),
  'activite_tele': ('la', 'la', 'التلفاز', 'التلفاز'),
  'activite_devoirs': ('mes', 'les', 'واجباتي', 'الواجبات'),
  'maison': ('la', 'la', 'المنزل', 'المنزل'),
  'ecole': ("l'", "l'", 'المدرسة', 'المدرسة'),
  'toilettes': ('les', 'les', 'المرحاض', 'المرحاض'),
  'activite_parc': ('le', 'le', 'المنتزه', 'المنتزه'),
  'activite_voiture': ('la', 'la', 'السيارة', 'السيارة'),
  'lieu_classe': ('la', 'la', 'القسم', 'القسم'),
  'lieu_chambre': ('la', 'la', 'الغرفة', 'الغرفة'),
  'lieu_cuisine': ('la', 'la', 'المطبخ', 'المطبخ'),
  'lieu_jardin': ('le', 'le', 'الحديقة', 'الحديقة'),
  'lieu_magasin': ('le', 'le', 'المتجر', 'المتجر'),
  'lieu_piscine': ('la', 'la', 'المسبح', 'المسبح'),
  'lieu_plage': ('la', 'la', 'الشاطئ', 'الشاطئ'),
  'lieu_hopital': ("l'", "l'", 'المستشفى', 'المستشفى'),
  'lieu_mosquee': ('la', 'la', 'المسجد', 'المسجد'),
};

/// Un état : masculin, féminin, pluriel masculin, pluriel féminin.
const Map<String, (List<String>, List<String>)> _adjectives = {
  'content': (
    ['content', 'contente', 'contents', 'contentes'],
    ['سعيد', 'سعيدة', 'سعداء', 'سعيدات'],
  ),
  'triste': (
    ['triste', 'triste', 'tristes', 'tristes'],
    ['حزين', 'حزينة', 'حزينون', 'حزينات'],
  ),
  'en_colere': (
    ['en colère', 'en colère', 'en colère', 'en colère'],
    ['غاضب', 'غاضبة', 'غاضبون', 'غاضبات'],
  ),
  'etat_fatigue': (
    ['fatigué', 'fatiguée', 'fatigués', 'fatiguées'],
    ['متعب', 'متعبة', 'متعبون', 'متعبات'],
  ),
  'etat_malade': (
    ['malade', 'malade', 'malades', 'malades'],
    ['مريض', 'مريضة', 'مرضى', 'مريضات'],
  ),
};

/// Ce qu'on « a » : faim, soif, mal, peur (avec sa forme arabe).
const Map<String, String> _feelings = {
  'etat_faim': 'الجوع',
  'etat_soif': 'العطش',
  'etat_mal': 'الألم',
  'peur': 'الخوف',
};

const Set<String> _drinks = {
  'eau',
  'aliment_lait',
  'aliment_jus',
  'aliment_the',
};

const Set<String> _games = {
  'activite_ballon',
  'activite_tablette',
  'activite_puzzle',
  'activite_poupee',
  'activite_cubes',
};

const Set<String> _quickWords = {
  'mot_donne',
  'mot_aide_moi',
  'mot_encore',
  'mot_fini',
  'mot_oui',
  'mot_non',
  'jai_mal',
  'aide',
};

/// La nature de [p] dans une phrase.
WordKind wordKindOf(Pictogram p) {
  if (_pronouns.containsKey(p.id)) return WordKind.pronoun;
  if (_verbOf(p) != null) return WordKind.verb;
  if (_quickWords.contains(p.id)) return WordKind.quick;
  if (_feelings.containsKey(p.id)) return WordKind.feeling;
  if (_drinks.contains(p.id)) return WordKind.drink;
  if (_games.contains(p.id)) return WordKind.game;
  return switch (sentenceRoleOf(p)) {
    roleLink => WordKind.link,
    roleSubject => WordKind.person,
    rolePlace => WordKind.place,
    roleAdjective => WordKind.adjective,
    roleWord => WordKind.quick,
    _ => p.category == sentenceCategoryFood ? WordKind.food : WordKind.thing,
  };
}

/// Celui qui fait l'action.
class _Subject {
  const _Subject(this.fr, this.ar, {this.female = false, this.dual = false});

  final int fr;
  final int ar;
  final bool female;

  /// Deux personnes (« maman et papa ») : duel en arabe.
  final bool dual;

  bool get plural => fr >= 3;
}

/// Le duel d'un verbe arabe : يأكل → يأكلان, يقرأ → يقرآن.
String _arabicDual(_Verb verb, bool female) {
  var base = verb.ar[2];
  if (base.isEmpty) return '';
  if (female) base = base.replaceFirst('ي', 'ت');
  return base.endsWith('أ')
      ? '${base.substring(0, base.length - 1)}آن'
      : '$baseان';
}

String _arabicVerb(_Verb verb, _Subject s) =>
    s.dual ? _arabicDual(verb, s.female) : verb.ar[s.ar];

/// Après « أن » et « ل » : يأكلون → يأكلوا, يأكلان → يأكلا.
String _arabicSubjunctive(_Verb verb, _Subject s) {
  final form = _arabicVerb(verb, s);
  if (s.dual && form.endsWith('ن')) return form.substring(0, form.length - 1);
  if (form.endsWith('ون')) return '${form.substring(0, form.length - 1)}ا';
  return form;
}

bool _startsWithVowel(String word) =>
    word.isNotEmpty && 'aàâeéèêiîoôuyœ'.contains(word[0].toLowerCase());

/// « à » + article : au, à la, à l', aux.
String _contractTo(String article) => switch (article) {
  'le' => 'au',
  'les' => 'aux',
  "l'" => "à l'",
  '' => 'à',
  _ => 'à $article',
};

String _attach(String article, String word) => article.isEmpty
    ? word
    : article.endsWith("'")
    ? '$article$word'
    : '$article $word';

/// « ل » devant un nom arabe : لأمي, للمعلمة.
String _arabicFor(String word) =>
    word.startsWith('ال') ? 'لل${word.substring(2)}' : 'ل$word';

String _arabicBy(String word) => 'ب$word';

/// À quoi sert le mot dans la phrase.
enum _Use { subject, conjugated, infinitive, complement, link, quick }

/// Résultat de la lecture d'une suite de mots.
class _Analysis {
  final List<String> fr = [];
  final List<String> ar = [];
  final List<_Use> uses = [];

  _Subject? subject;
  _Verb? verb;
  _Case nounCase = _Case.indefinite;
  String arabicTo = '';
  bool negative = false;

  /// Le complément courant est-il celui d'un mot de liaison.
  String? lastLink;

  /// Nom, mode et nature du dernier mot avant un « et » / « ou ».
  Pictogram? beforeLink;
  _Use? useBeforeLink;
}

_Analysis _analyze(List<Pictogram> words) {
  final a = _Analysis();
  // Une nouvelle proposition (début, « mais », « parce que »).
  var clauseStart = true;

  for (var i = 0; i < words.length; i++) {
    final p = words[i];
    final kind = wordKindOf(p);
    final previous = i == 0 ? null : words[i - 1];
    final next = i + 1 < words.length ? words[i + 1] : null;
    final nextKind = next == null ? null : wordKindOf(next);
    final link = previous != null && wordKindOf(previous) == WordKind.link
        ? previous.id
        : null;
    final joins = link == 'lien_et' || link == 'lien_ou';

    void put(String fr, String ar, _Use use) {
      a.fr.add(fr);
      a.ar.add(ar);
      a.uses.add(use);
    }

    switch (kind) {
      case WordKind.link:
        a.beforeLink = previous;
        a.useBeforeLink = a.uses.isEmpty ? null : a.uses.last;
        if (p.id != 'lien_et' && p.id != 'lien_ou') a.lastLink = p.id;
        final mergesPronoun = nextKind == WordKind.pronoun;
        switch (p.id) {
          case 'lien_avec':
            put('avec', mergesPronoun ? '' : 'مع', _Use.link);
            a.nounCase = _Case.accompany;
            a.arabicTo = '';
          case 'lien_dans':
            put('dans', 'في', _Use.link);
            a.nounCase = _Case.inside;
            a.arabicTo = '';
          case 'lien_pour':
            put(
              'pour',
              mergesPronoun ||
                      nextKind == WordKind.person ||
                      nextKind == WordKind.verb
                  ? ''
                  : 'من أجل',
              _Use.link,
            );
            a.nounCase = _Case.definite;
            a.arabicTo = '';
          case 'lien_mais' || 'lien_parce_que':
            final because = p.id == 'lien_parce_que';
            final elide =
                because &&
                next != null &&
                _startsWithVowel(next.labelFr) &&
                (nextKind == WordKind.pronoun || nextKind == WordKind.person);
            put(
              because ? (elide ? "parce qu'" : 'parce que') : 'mais',
              mergesPronoun ? '' : (because ? 'لأن' : 'لكن'),
              _Use.link,
            );
            clauseStart = true;
            a
              ..subject = null
              ..verb = null
              ..negative = false
              ..nounCase = _Case.indefinite
              ..arabicTo = '';
          default:
            put(p.labelFr, p.labelAr, _Use.link);
        }

      case WordKind.pronoun:
        final pronoun = _pronouns[p.id]!;
        if (link == 'lien_avec' || link == 'lien_pour') {
          final base = link == 'lien_avec' ? 'مع' : 'ل';
          put(pronoun.tonic, '$base${pronoun.suffix}', _Use.complement);
        } else {
          a.subject = _Subject(pronoun.fr, pronoun.ar, female: pronoun.female);
          var fr = p.labelFr;
          if (p.id == 'mot_je' && next != null) {
            final verb = _verbOf(next);
            if (verb != null && _startsWithVowel(verb.fr[0])) fr = "j'";
          }
          var ar = p.labelAr;
          if (link == 'lien_parce_que' || link == 'lien_mais') {
            final base = link == 'lien_parce_que' ? 'لأن' : 'لكن';
            // لأنني : un « ن » de plus devant « ي ».
            ar = p.id == 'mot_je' ? '$baseني' : '$base${pronoun.suffix}';
          }
          put(fr, ar, _Use.subject);
          clauseStart = false;
        }

      case WordKind.person:
        final female = _isFemale(p);
        final addsSubject =
            joins && a.useBeforeLink == _Use.subject && a.verb == null;
        if (clauseStart || addsSubject) {
          final before = addsSubject ? a.subject : null;
          a.subject = before == null
              ? _Subject(2, female ? 3 : 2, female: female)
              : _Subject(
                  5,
                  before.female && female ? 7 : 6,
                  female: before.female && female,
                  // Trois personnes ou plus : pluriel.
                  dual: before.fr == 2,
                );
          put(p.labelFr, p.labelAr, _Use.subject);
          clauseStart = false;
        } else {
          final withFor =
              link == 'lien_pour' || (joins && a.lastLink == 'lien_pour');
          put(
            p.labelFr,
            withFor && !joins ? _arabicFor(p.labelAr) : p.labelAr,
            _Use.complement,
          );
        }

      case WordKind.verb:
        final verb = _verbOf(p)!;
        final subject = a.subject;
        final afterVerb = previous != null && _verbOf(previous) != null;
        final repeats = joins ? a.useBeforeLink : null;
        final infinitive =
            afterVerb ||
            link == 'lien_pour' ||
            repeats == _Use.infinitive ||
            subject == null;
        if (!infinitive) {
          // « je vais manger » : futur en arabe (سوف آكل).
          final future =
              p.id == 'mot_vais' &&
              nextKind == WordKind.verb &&
              !_verbOf(next!)!.custom;
          put(
            verb.fr[subject.fr],
            future ? 'سوف' : _arabicVerb(verb, subject),
            _Use.conjugated,
          );
          a.negative = verb.negative;
        } else {
          final s = subject ?? const _Subject(0, 0);
          final String ar;
          if (verb.custom) {
            // Le nom de l'action : « للجري » après « pour » et « vais ».
            final toward =
                link == 'lien_pour' || (afterVerb && previous.id == 'mot_vais');
            ar = toward ? _arabicFor(p.labelAr) : p.labelAr;
          } else if (link == 'lien_pour') {
            ar = 'ل${_arabicSubjunctive(verb, s)}';
          } else if (afterVerb && previous.id == 'mot_vais') {
            ar = _arabicVerb(verb, s);
          } else if (afterVerb || repeats == _Use.infinitive) {
            ar = subject == null
                ? p.labelAr
                : repeats == _Use.infinitive
                ? _arabicSubjunctive(verb, s)
                : 'أن ${_arabicSubjunctive(verb, s)}';
          } else {
            ar = p.labelAr;
          }
          put(verb.infinitive, ar, _Use.infinitive);
        }
        a
          ..verb = verb
          ..nounCase = verb.nounCase
          ..arabicTo = verb.arabicTo
          ..lastLink = link == 'lien_pour' ? 'lien_pour' : null;
        clauseStart = false;

      case WordKind.food ||
          WordKind.drink ||
          WordKind.game ||
          WordKind.place ||
          WordKind.thing:
        final noun = _nouns[p.id];
        final (indefinite, definite, arIndefinite, arDefinite) =
            noun ?? (p.articleFr, p.articleFr, p.labelAr, p.labelAr);
        final String fr;
        final String ar;
        switch (a.nounCase) {
          case _Case.to:
            fr = _attach(_contractTo(noun == null ? '' : definite), p.labelFr);
            ar = a.arabicTo == 'ب'
                ? _arabicBy(arDefinite)
                : '${a.arabicTo}$arDefinite';
          case _Case.definite || _Case.inside || _Case.accompany:
            fr = _attach(definite, p.labelFr);
            ar = arDefinite;
          case _Case.indefinite:
            // « je ne veux pas de pomme », « d'orange ».
            final partitive = const {
              'un',
              'une',
              'du',
              'des',
              "de l'",
            }.contains(indefinite);
            final article = a.negative && partitive
                ? (_startsWithVowel(p.labelFr) ? "d'" : 'de')
                : indefinite;
            fr = _attach(article, p.labelFr);
            ar = arIndefinite;
        }
        put(fr, ar, _Use.complement);
        clauseStart = false;

      case WordKind.adjective:
        final forms = _adjectives[p.id];
        final s = a.subject;
        if (forms == null || s == null) {
          put(p.labelFr, p.labelAr, _Use.complement);
        } else {
          final index = (s.plural ? 2 : 0) + (s.female ? 1 : 0);
          put(
            forms.$1[index],
            s.dual
                // سعيدان / سعيدتان
                ? (s.female ? '${forms.$2[0]}تان' : '${forms.$2[0]}ان')
                : forms.$2[index],
            _Use.complement,
          );
        }

      case WordKind.feeling:
        put(
          p.labelFr,
          a.arabicTo == 'ب' ? _arabicBy(_feelings[p.id]!) : p.labelAr,
          _Use.complement,
        );

      case WordKind.quick:
        put(p.labelFr, p.labelAr, _Use.quick);
        a
          ..nounCase = _Case.indefinite
          ..arabicTo = ''
          ..negative = false;
        // « merci maman » : maman n'est pas celle qui fait l'action.
        clauseStart = false;
    }
  }
  return a;
}

/// Le texte de chaque mot dans la phrase, en [language] : « Je », « veux »,
/// « manger », « une pomme ». Vide si le mot est collé au suivant.
List<String> sentenceTokens(List<Pictogram> words, String language) {
  final analysis = _analyze(words);
  return language == 'ar' ? analysis.ar : analysis.fr;
}

/// La phrase entière en [language].
String sentenceText(List<Pictogram> words, String language) {
  final buffer = StringBuffer();
  var glue = true;
  for (final token in sentenceTokens(words, language)) {
    if (token.isEmpty) continue;
    if (!glue) buffer.write(' ');
    buffer.write(token);
    // « j' », « qu' » et « و » se collent au mot suivant.
    glue = token.endsWith("'") || token == 'و';
  }
  var text = buffer.toString();
  if (text.isEmpty) return text;
  if (language != 'ar') text = text[0].toUpperCase() + text.substring(1);
  return '$text.';
}

/// Les étapes montrées à l'enfant.
enum SentenceStep { who, action, complement, link }

/// Un groupe de mots possibles (onglet) : sa clé de traduction et ses mots.
class WordGroup {
  const WordGroup(this.id, this.words);

  /// Clé sous `communication.groups`.
  final String id;
  final List<Pictogram> words;
}

/// Ce que l'enfant peut choisir maintenant.
class NextWords {
  const NextWords(this.step, this.question, this.groups);

  final SentenceStep step;

  /// Clé sous `communication.questions` (« Qui ? », « Fait quoi ? »).
  final String question;
  final List<WordGroup> groups;

  Set<String> get ids => {
    for (final group in groups)
      for (final word in group.words) word.id,
  };
}

/// Les mots possibles après [words], parmi [available] : un seul choix par
/// étape (une personne, puis une action, puis un complément…).
NextWords nextWords(List<Pictogram> words, List<Pictogram> available) {
  final ids = {for (final p in available) p.id};
  final byKind = <WordKind, List<Pictogram>>{};
  for (final p in available) {
    // Les étapes de routine ne sont pas des mots de phrase ; « oui » et
    // « non » de l'enfant remplacent ceux de l'app.
    if (p.category == 'routine' || p.id == 'aide') continue;
    if (p.id == 'mot_oui' && ids.contains('oui')) continue;
    if (p.id == 'mot_non' && ids.contains('non')) continue;
    byKind.putIfAbsent(wordKindOf(p), () => []).add(p);
  }
  List<Pictogram> of(WordKind kind) => byKind[kind] ?? const [];

  // À l'infinitif, on préfère le pictogramme de base de l'enfant.
  final infinitives = [
    for (final p in of(WordKind.verb))
      if (_verbOf(p)!.action &&
          !_verbAliases.entries.any(
            (e) =>
                e.value == p.id &&
                e.key != 'activite_dessiner' &&
                ids.contains(e.key),
          ) &&
          p.id != 'activite_dessiner')
        p,
  ];
  final conjugated = [
    for (final p in of(WordKind.verb))
      if (!_verbAliases.containsKey(p.id) && !_verbOf(p)!.custom) p,
  ];

  WordGroup group(String id, Iterable<Pictogram> list) =>
      WordGroup(id, list.toList());
  NextWords make(SentenceStep step, String question, List<WordGroup> groups) =>
      NextWords(step, question, [
        for (final g in groups)
          if (g.words.isNotEmpty) g,
      ]);

  const groupIds = {
    WordKind.pronoun: 'pronouns',
    WordKind.person: 'persons',
    WordKind.food: 'foods',
    WordKind.drink: 'drinks',
    WordKind.game: 'games',
    WordKind.thing: 'things',
    WordKind.place: 'places',
    WordKind.adjective: 'adjectives',
    WordKind.feeling: 'feelings',
  };
  WordGroup kindGroup(WordKind kind, [bool Function(Pictogram p)? where]) =>
      group(groupIds[kind]!, of(kind).where(where ?? (_) => true));

  if (words.isEmpty) {
    return make(SentenceStep.who, 'who', [
      kindGroup(WordKind.pronoun),
      kindGroup(WordKind.person),
      group('quick', of(WordKind.quick)),
    ]);
  }

  final a = _analyze(words);
  final last = words.last;
  final lastKind = wordKindOf(last);
  final lastUse = a.uses.last;

  NextWords links({Set<String> except = const {}, Set<String>? only}) {
    return make(SentenceStep.link, 'link', [
      group(
        'links',
        of(WordKind.link).where(
          (p) =>
              !except.contains(p.id) && (only == null || only.contains(p.id)),
        ),
      ),
    ]);
  }

  switch (lastKind) {
    case WordKind.link:
      final used = {for (final w in words) w.id};
      bool fresh(Pictogram p) => !used.contains(p.id);
      switch (last.id) {
        case 'lien_dans':
          return make(SentenceStep.complement, 'where', [
            kindGroup(WordKind.place),
          ]);
        case 'lien_avec':
          return make(SentenceStep.complement, 'with', [
            kindGroup(WordKind.person, fresh),
            kindGroup(WordKind.pronoun, fresh),
            kindGroup(WordKind.game),
          ]);
        case 'lien_pour':
          return make(SentenceStep.complement, 'for', [
            group('actions', infinitives),
            kindGroup(WordKind.person, fresh),
            kindGroup(WordKind.pronoun, fresh),
          ]);
        case 'lien_mais' || 'lien_parce_que':
          return make(SentenceStep.who, 'who', [
            kindGroup(WordKind.pronoun),
            kindGroup(WordKind.person),
          ]);
        default: // et, ou : la même sorte de mot
          final before = a.beforeLink;
          if (before == null) {
            return make(SentenceStep.who, 'who', [
              kindGroup(WordKind.pronoun),
              kindGroup(WordKind.person),
            ]);
          }
          final kind = wordKindOf(before);
          if (kind == WordKind.verb) {
            return make(SentenceStep.action, 'action', [
              group(
                'actions',
                (a.useBeforeLink == _Use.infinitive ? infinitives : conjugated)
                    .where((p) => fresh(p) && _verbOf(p)!.action),
              ),
            ]);
          }
          if (kind == WordKind.person || kind == WordKind.pronoun) {
            return make(
              a.useBeforeLink == _Use.subject
                  ? SentenceStep.who
                  : SentenceStep.complement,
              'who',
              [kindGroup(WordKind.person, fresh)],
            );
          }
          // « une pomme et… » : aliments et boissons vont ensemble si le
          // verbe le permet (« je veux »).
          final verb = a.verb;
          final kinds = {
            kind,
            if (a.lastLink == null && verb != null)
              for (final k in verb.complements)
                if (groupIds.containsKey(k) &&
                    k != WordKind.person &&
                    k != WordKind.place)
                  k,
          };
          return make(SentenceStep.complement, 'what', [
            for (final k in kinds)
              if (groupIds.containsKey(k))
                kindGroup(
                  k,
                  (p) =>
                      fresh(p) &&
                      (verb?.only == null ||
                          a.lastLink != null ||
                          verb!.only!.contains(p.id)),
                ),
          ]);
      }

    case WordKind.pronoun || WordKind.person:
      if (lastUse == _Use.subject) {
        return make(SentenceStep.action, 'action', [
          group('actions', conjugated),
          // « maman et papa » ; pas « je et papa ».
          if (lastKind == WordKind.person)
            group('links', of(WordKind.link).where((p) => p.id == 'lien_et')),
        ]);
      }
      return links(except: {?a.lastLink});

    case WordKind.verb:
      final verb = _verbOf(last)!;
      final question =
          verb.complements.length == 1 &&
              verb.complements.first == WordKind.place
          ? 'where'
          : verb.complements.contains(WordKind.adjective) ||
                verb.complements.contains(WordKind.feeling)
          ? 'how'
          : 'what';
      final groups = [
        if (verb.thenInfinitive)
          group('actions', infinitives.where((p) => _verbOf(p) != verb)),
        for (final kind in verb.complements)
          kindGroup(
            kind,
            (p) =>
                (verb.only == null || verb.only!.contains(p.id)) &&
                // On ne « va » pas à la voiture.
                !(verb.nounCase == _Case.to && p.id == 'activite_voiture'),
          ),
        if (!verb.needsMore) group('links', of(WordKind.link)),
      ];
      return make(
        verb.complements.isEmpty && !verb.thenInfinitive
            ? SentenceStep.link
            : SentenceStep.complement,
        verb.complements.isEmpty && !verb.thenInfinitive ? 'link' : question,
        groups,
      );

    case WordKind.quick:
      switch (last.id) {
        case 'mot_donne' || 'mot_encore':
          return make(SentenceStep.complement, 'what', [
            kindGroup(WordKind.food),
            kindGroup(WordKind.drink),
            kindGroup(WordKind.game),
            kindGroup(WordKind.thing),
          ]);
        case 'mot_aide_moi':
          return links(only: {'lien_pour', 'lien_dans'});
        case 'jai_mal':
          return links(only: {'lien_mais', 'lien_parce_que'});
        default: // oui, non, merci, fini… : à quelqu'un
          return make(SentenceStep.who, 'who', [kindGroup(WordKind.person)]);
      }

    default:
      return links(
        except: {
          ?a.lastLink,
          // « à la maison dans… » : un seul lieu.
          if (lastKind == WordKind.place) 'lien_dans',
        },
      );
  }
}

/// Garde le début correct de [words] : après un changement (une autre
/// personne, une autre action), les mots qui ne vont plus sont retirés.
List<Pictogram> validPrefix(
  List<Pictogram> words,
  List<Pictogram> available, {
  int from = 0,
}) {
  for (var i = from; i < words.length; i++) {
    final before = words.sublist(0, i);
    if (!nextWords(before, available).ids.contains(words[i].id)) return before;
  }
  return words;
}

/// Position du premier mot de l'étape [step] dans la phrase (« qui » ou
/// « action »), pour le remplacer ; -1 s'il n'y en a pas.
int firstIndexOf(List<Pictogram> words, SentenceStep step) {
  final uses = _analyze(words).uses;
  return switch (step) {
    SentenceStep.who => uses.indexOf(_Use.subject),
    SentenceStep.action => uses.indexOf(_Use.conjugated),
    _ => -1,
  };
}
