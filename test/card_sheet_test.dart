import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/week_stats.dart';
import 'package:autism_app/features/cards/card_sheet.dart';

const _card = PrintableCard(
  image: 'assets/pictograms/manger.webp',
  labelFr: 'manger',
  labelAr: 'أكل',
  role: 'verbe',
);

CardSheet _sheet(CardTemplate template, int count, CardSize size) =>
    CardSheet(template: template, cards: List.filled(count, _card), size: size);

void main() {
  test('Les cartes tiennent sur une feuille A4', () {
    for (final (size, columns, rows) in [
      (CardSize.small, 4, 6),
      (CardSize.medium, 3, 4),
      (CardSize.large, 2, 3),
    ]) {
      final sheet = _sheet(CardTemplate.cards, 1, size);
      expect((sheet.columns, sheet.rows), (columns, rows), reason: '$size');
    }
  });

  test('Nombre de pages : une carte de trop ouvre une nouvelle page', () {
    expect(_sheet(CardTemplate.cards, 12, CardSize.medium).pageCount, 1);
    expect(_sheet(CardTemplate.cards, 13, CardSize.medium).pageCount, 2);
    expect(_sheet(CardTemplate.cards, 0, CardSize.medium).pageCount, 0);
    expect(_sheet(CardTemplate.choice, 4, CardSize.large).pageCount, 1);
  });

  test('Une longue routine continue sur la bande d’à côté', () {
    final sheet = _sheet(CardTemplate.routine, 9, CardSize.medium);
    expect(sheet.stepsPerStrip, 4);
    expect(sheet.stripsPerPage, 2);
    // 3 bandes : 2 sur la première page, 1 sur la deuxième.
    expect(sheet.pageCount, 2);
  });

  test('Les mots suivent le choix du parent', () {
    expect(_card.words(CardWords.none), isEmpty);
    expect(_card.words(CardWords.french), ['manger']);
    expect(_card.words(CardWords.arabic), ['أكل']);
    expect(_card.words(CardWords.both), ['manger', 'أكل']);
  });

  test('La carte garde le rôle du pictogramme', () {
    const picto = Pictogram(
      id: 'x',
      labelFr: 'mamie',
      labelAr: 'جدتي',
      image: '',
      category: 'personnes',
      role: 'sujet',
    );
    expect(PrintableCard.of(picto).role, 'sujet');
  });

  test('chunked coupe une liste sans rien perdre', () {
    expect(chunked([1, 2, 3, 4, 5], 2), [
      [1, 2],
      [3, 4],
      [5],
    ]);
    expect(chunked(<int>[], 2), isEmpty);
  });

  test('Les cartes imprimées sont gardées dans la semaine', () {
    final week = WeekStats.fromMap(DateTime(2026, 12, 7), {'cartes': 12});
    expect(week.printedCards, 12);
    expect(week.toMap()['cartes'], 12);
  });
}
