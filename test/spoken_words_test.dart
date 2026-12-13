import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/features/parent/spoken_words.dart';

List<String> _fr(String heard) => splitSpokenWords(heard, language: 'fr');
List<String> _ar(String heard) => splitSpokenWords(heard, language: 'ar');

void main() {
  test('Mots séparés par des virgules', () {
    expect(_fr('Pomme, banane, lait'), ['pomme', 'banane', 'lait']);
    expect(_fr('la pomme, le petit déjeuner et du lait.'), [
      'pomme',
      'petit déjeuner',
      'lait',
    ]);
  });

  test('Sans virgule, comme la reconnaissance vocale', () {
    expect(_fr('pomme banane lait'), ['pomme', 'banane', 'lait']);
    expect(_fr('une pomme une banane et du lait'), ['pomme', 'banane', 'lait']);
    expect(_fr('du pain de la confiture de l’eau'), [
      'pain',
      'confiture',
      'eau',
    ]);
  });

  test('Les noms composés restent ensemble', () {
    expect(_fr('pomme de terre brosse à dents'), [
      'pomme de terre',
      'brosse à dents',
    ]);
    expect(_fr("jus d'orange glace au chocolat"), [
      "jus d'orange",
      'glace au chocolat',
    ]);
  });

  test('Un seul mot : tout est gardé, sans l’article', () {
    expect(
      splitSpokenWords('le petit déjeuner', language: 'fr', several: false),
      ['petit déjeuner'],
    );
    expect(splitSpokenWords('  ', language: 'fr', several: false), isEmpty);
  });

  test('Arabe : virgules, « و » et article', () {
    expect(_ar('تفاح، موز، حليب'), ['تفاح', 'موز', 'حليب']);
    expect(_ar('تفاح وموز وحليب'), ['تفاح', 'موز', 'حليب']);
    expect(_ar('الحليب الماء'), ['حليب', 'ماء']);
    // « وردة » (rose) n'est pas « et … ».
    expect(_ar('شجرة وردة'), ['شجرة', 'وردة']);
  });

  test('Pas de doublon, et un nombre de mots limité', () {
    expect(_fr('lait lait pomme'), ['lait', 'pomme']);
    final many = List.generate(15, (i) => 'mot$i').join(', ');
    expect(_fr(many), hasLength(maxSpokenWords));
  });
}
