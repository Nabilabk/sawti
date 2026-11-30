import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/sentence_grammar.dart';
import 'package:autism_app/data/sentence_words.dart';

final _all = withSentenceWords(pictograms);

List<Pictogram> _w(String ids) => [
  for (final id in ids.split(' ')) _all.firstWhere((p) => p.id == id),
];

/// Phrase → (français, arabe).
const _cases = {
  'mot_je mot_veux manger aliment_pomme': (
    'Je veux manger une pomme.',
    'أنا أريد أن آكل تفاحة.',
  ),
  'mot_je mot_aime aliment_pomme': ("J'aime la pomme.", 'أنا أحب التفاح.'),
  'mot_je mot_ne_veux_pas aliment_orange': (
    "Je ne veux pas d'orange.",
    'أنا لا أريد برتقالة.',
  ),
  'mot_elle mot_mange aliment_pain': ('Elle mange du pain.', 'هي تأكل خبزا.'),
  'maman mot_bois eau': ("Maman boit de l'eau.", 'أمي تشرب ماء.'),
  'maman lien_et papa mot_mange aliment_riz': (
    'Maman et papa mangent du riz.',
    'أمي وأبي يأكلان أرزا.',
  ),
  'mot_nous mot_joue activite_ballon': (
    'Nous jouons au ballon.',
    'نحن نلعب بالكرة.',
  ),
  'mot_je mot_vais ecole': ("Je vais à l'école.", 'أنا أذهب إلى المدرسة.'),
  'mot_je mot_vais toilettes': (
    'Je vais aux toilettes.',
    'أنا أذهب إلى المرحاض.',
  ),
  'mot_je mot_vais manger': ('Je vais manger.', 'أنا سوف آكل.'),
  'mot_je mot_joue lien_dans maison': (
    'Je joue dans la maison.',
    'أنا ألعب في المنزل.',
  ),
  'mot_je mot_mange aliment_pomme lien_et aliment_banane': (
    'Je mange une pomme et une banane.',
    'أنا آكل تفاحة وموزة.',
  ),
  'mot_je mot_veux aliment_jus lien_ou aliment_lait': (
    'Je veux du jus ou du lait.',
    'أنا أريد عصيرا أو حليبا.',
  ),
  'mot_je mot_joue lien_avec mot_tu': ('Je joue avec toi.', 'أنا ألعب معك.'),
  'mot_je mot_joue lien_avec papa lien_et maman': (
    'Je joue avec papa et maman.',
    'أنا ألعب مع أبي وأمي.',
  ),
  'mot_je mot_vais maison lien_pour dormir': (
    'Je vais à la maison pour dormir.',
    'أنا أذهب إلى المنزل لأنام.',
  ),
  'mot_je mot_suis etat_fatigue': ('Je suis fatigué.', 'أنا متعب.'),
  'mot_elle mot_suis content': ('Elle est contente.', 'هي سعيدة.'),
  'mot_je mot_ai etat_faim': ("J'ai faim.", 'أنا أشعر بالجوع.'),
  'mot_je mot_dors lien_parce_que mot_je mot_suis etat_fatigue': (
    'Je dors parce que je suis fatigué.',
    'أنا أنام لأنني متعب.',
  ),
  'mot_il mot_mange lien_parce_que mot_il mot_ai etat_faim': (
    "Il mange parce qu'il a faim.",
    'هو يأكل لأنه يشعر بالجوع.',
  ),
  'mot_ils mot_veux manger': ('Ils veulent manger.', 'هم يريدون أن يأكلوا.'),
  'mot_donne aliment_pomme': ('Donne-moi une pomme.', 'أعطني تفاحة.'),
};

void main() {
  test('phrases correctes en français et en arabe', () {
    for (final MapEntry(:key, :value) in _cases.entries) {
      expect(sentenceText(_w(key), 'fr'), value.$1, reason: key);
      expect(sentenceText(_w(key), 'ar'), value.$2, reason: key);
    }
    expect(sentenceText(const [], 'fr'), isEmpty);
  });

  test('chacune de ces phrases peut être construite mot après mot', () {
    for (final key in _cases.keys) {
      final words = _w(key);
      expect(validPrefix(words, _all), hasLength(words.length), reason: key);
    }
  });

  Set<String> next(String ids) =>
      nextWords(ids.isEmpty ? const [] : _w(ids), _all).ids;

  test('une seule personne, puis une seule action, puis un complément', () {
    final start = nextWords(const [], _all);
    expect(start.step, SentenceStep.who);
    expect(start.ids, containsAll(['mot_je', 'mot_elles', 'maman', 'oui']));
    expect(start.ids, isNot(contains('mot_mange')));

    final action = nextWords(_w('mot_je'), _all);
    expect(action.step, SentenceStep.action);
    // Pas une deuxième personne.
    expect(action.ids, isNot(contains('mot_tu')));
    expect(action.ids, isNot(contains('aliment_pomme')));

    final complement = nextWords(_w('mot_je mot_mange'), _all);
    expect(complement.step, SentenceStep.complement);
    expect(complement.ids, contains('aliment_pomme'));
    expect(complement.ids, isNot(contains('eau')));
    expect(complement.ids, isNot(contains('mot_bois')));

    // Après le complément : seulement les mots de liaison.
    final link = nextWords(_w('mot_je mot_mange aliment_pomme'), _all);
    expect(link.step, SentenceStep.link);
    expect(link.ids, containsAll(['lien_dans', 'lien_et', 'lien_pour']));
    expect(link.ids, isNot(contains('aliment_banane')));
  });

  test('« dans » propose des lieux', () {
    final ids = next('mot_je mot_joue lien_dans');
    expect(ids, containsAll(['ecole', 'maison', 'toilettes', 'lieu_jardin']));
    expect({for (final id in ids) wordKindOf(_w(id).single)}, {
      WordKind.place,
    });
  });

  test('« et » et « ou » proposent la même sorte de mot', () {
    final food = next('mot_je mot_mange aliment_pomme lien_et');
    expect(food, contains('aliment_banane'));
    // Pas deux fois le même mot, ni autre chose que des aliments.
    expect(food, isNot(contains('aliment_pomme')));
    expect(food, isNot(contains('ecole')));
    expect(next('mot_je mot_vais ecole lien_ou'), contains('maison'));
    expect(next('maman lien_et'), contains('papa'));
    expect(next('maman lien_et'), isNot(contains('mot_je')));
  });

  test('« avec », « pour », « mais » et « parce que »', () {
    expect(
      next('mot_je mot_joue lien_avec'),
      containsAll(['maman', 'mot_tu', 'activite_ballon']),
    );
    expect(next('mot_je mot_joue lien_avec'), isNot(contains('mot_je')));
    expect(
      next('mot_je mot_vais maison lien_pour'),
      containsAll(['manger', 'dormir', 'maman']),
    );
    expect(
      next('mot_je mot_mange lien_parce_que'),
      containsAll(['mot_je', 'maman']),
    );
  });

  test('chaque verbe propose ses propres compléments', () {
    expect(next('mot_je mot_bois'), contains('eau'));
    expect(next('mot_je mot_bois'), isNot(contains('aliment_pomme')));
    expect(next('mot_je mot_lis'), contains('activite_livre'));
    expect(next('mot_je mot_suis'), contains('content'));
    expect(next('mot_je mot_suis'), isNot(contains('etat_faim')));
    expect(next('mot_je mot_ai'), contains('etat_faim'));
    // « Je veux » : une action ou une chose, pas une étape de routine.
    expect(next('mot_je mot_veux'), containsAll(['manger', 'aliment_pomme']));
    expect(next('mot_je mot_veux'), isNot(contains('reveil')));
  });

  test('changer la personne garde la phrase, changer l’action la coupe', () {
    final words = _w('mot_je mot_mange aliment_pomme');
    final other = [..._w('maman'), ...words.skip(1)];
    expect(validPrefix(other, _all), hasLength(3));
    expect(sentenceText(other, 'fr'), 'Maman mange une pomme.');
    final drink = [words[0], ..._w('mot_bois'), words[2]];
    expect(validPrefix(drink, _all).map((p) => p.id), ['mot_je', 'mot_bois']);
    expect(firstIndexOf(words, SentenceStep.who), 0);
    expect(firstIndexOf(words, SentenceStep.action), 1);
  });

  test('parcours de nombreuses phrases : un texte par mot, sans erreur', () {
    var count = 0;
    void walk(List<Pictogram> words) {
      count++;
      for (final language in ['fr', 'ar']) {
        expect(sentenceTokens(words, language), hasLength(words.length));
      }
      if (words.length >= 5) return;
      for (final group in nextWords(words, _all).groups) {
        // Deux mots par groupe suffisent à couvrir les chemins.
        for (final p in group.words.take(2)) {
          walk([...words, p]);
        }
      }
    }

    walk(const []);
    expect(count, greaterThan(500));
  });

  test('un pictogramme du parent est accepté', () {
    const mine = Pictogram(
      id: 'x1',
      labelFr: 'crêpe',
      labelAr: 'فطيرة',
      image: 'assets/pictograms/manger.webp',
      category: sentenceCategoryFood,
    );
    final all = [..._all, mine];
    expect(nextWords(_w('mot_je mot_mange'), all).ids, contains('x1'));
    expect(
      sentenceText([..._w('mot_je mot_mange'), mine], 'fr'),
      'Je mange crêpe.',
    );
  });
}
