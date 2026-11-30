import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/features/search/parent_search_screen.dart';

void main() {
  test('sans accents ni majuscules', () {
    expect(normalizeForSearch('  Médecin  À  l’École '), "medecin a l'ecole");
    expect(matchesSearch(normalizeForSearch('ECOLE'), ['École']), isTrue);
  });

  test('arabe : voyelles courtes, tatweel et formes de alif ignorées', () {
    expect(normalizeForSearch('مَدْرَسَة'), normalizeForSearch('مدرسه'));
    expect(normalizeForSearch('أكل'), normalizeForSearch('اكل'));
    expect(normalizeForSearch('مـــاء'), 'ماء');
    expect(matchesSearch(normalizeForSearch('مستشفى'), ['المستشفي']), isTrue);
  });

  test('une recherche vide ne trouve rien', () {
    expect(matchesSearch('', ['tout']), isFalse);
  });
}
