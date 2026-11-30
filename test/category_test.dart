import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/pictogram_category.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/sentence_grammar.dart';
import 'package:autism_app/data/sentence_words.dart';

Pictogram _verb(String fr, String ar) => Pictogram(
  id: 'x_$fr',
  labelFr: fr,
  labelAr: ar,
  image: 'assets/pictograms/jouer.webp',
  category: sentenceCategoryActions,
);

void main() {
  final category = PictogramCategory(
    id: 'c1',
    labelFr: 'Animaux',
    labelAr: 'حيوانات',
    pictogramIds: const ['manger', 'boire', 'eau', 'aliment_pomme'],
    createdAt: DateTime(2026, 11, 29),
  );

  test('actions, aliments et activités sont proposés', () {
    expect(
      addableCategories,
      containsAll([
        'besoins',
        sentenceCategoryActions,
        sentenceCategoryFood,
        sentenceCategoryActivities,
      ]),
    );
  });

  group('catégorie du parent', () {
    test('4 pictogrammes au minimum, et ses deux noms', () {
      expect(category.isValid, isTrue);
      PictogramCategory with_({List<String>? ids, String? ar}) =>
          PictogramCategory(
            id: '',
            labelFr: 'Animaux',
            labelAr: ar ?? 'حيوانات',
            pictogramIds: ids ?? category.pictogramIds,
            createdAt: category.createdAt,
          );
      expect(with_(ids: const ['a', 'b', 'c']).isValid, isFalse);
      expect(with_(ar: ' ').isValid, isFalse);
    });

    test('relue depuis Firestore / Hive', () {
      final copy = PictogramCategory.fromMap('c1', category.toMap());
      expect(copy.labelFr, 'Animaux');
      expect(copy.labelAr, 'حيوانات');
      expect(copy.pictogramIds, category.pictogramIds);
      expect(copy.createdAt, category.createdAt);
    });

    test('ses images gardent aussi leur catégorie d’origine', () {
      const added = Pictogram(
        id: 'chat',
        labelFr: 'chat',
        labelAr: 'قطة',
        image: 'assets/pictograms/jouer.webp',
        category: 'c1',
      );
      final groups = groupByCategory(
        [...withSentenceWords(pictograms), added],
        [category],
      );
      expect(
        groups['c1']!.map((p) => p.id),
        unorderedEquals(['chat', 'manger', 'boire', 'eau', 'aliment_pomme']),
      );
      expect(groups['besoins']!.map((p) => p.id), contains('manger'));
      // Les actions à l'infinitif, sans les verbes conjugués.
      final actions = groups[sentenceCategoryActions]!.map((p) => p.id);
      expect(actions, hasLength(12));
      expect(actions, contains('action_courir'));
      expect(actions, isNot(contains('mot_lis')));
      // Les pronoms et petits mots ne sont pas des images à choisir.
      expect(groups.containsKey(sentenceCategoryLinks), isFalse);
      expect(
        groupByCategory(
          pictograms,
          const [],
          first: const ['routine'],
        ).keys.first,
        'routine',
      );
    });
  });

  group('verbe ajouté par le parent', () {
    final run = _verb('courir', 'الجري');
    final all = [...withSentenceWords(pictograms), run];
    List<Pictogram> w(String ids) => [
      for (final id in ids.split(' ')) all.firstWhere((p) => p.id == id),
    ];

    test('il s’emploie à l’infinitif', () {
      expect(wordKindOf(run), WordKind.verb);
      for (final (ids, fr, ar) in [
        ('mot_je mot_veux', 'Je veux courir.', 'أنا أريد الجري.'),
        ('mot_je mot_aime', "J'aime courir.", 'أنا أحب الجري.'),
        ('mot_je mot_vais', 'Je vais courir.', 'أنا أذهب للجري.'),
      ]) {
        expect(nextWords(w(ids), all).ids, contains(run.id), reason: ids);
        expect(sentenceText([...w(ids), run], 'fr'), fr);
        expect(sentenceText([...w(ids), run], 'ar'), ar);
      }
      // Sa conjugaison est inconnue : pas juste après la personne.
      expect(nextWords(w('mot_je'), all).ids, isNot(contains(run.id)));
      expect(
        sentenceText([...w('mot_je mot_vais maison lien_pour'), run], 'ar'),
        'أنا أذهب إلى المنزل للجري.',
      );
    });

    test('un verbe connu se conjugue comme celui de l’app', () {
      final eat = _verb('Manger', 'أكل');
      expect(
        sentenceText([...w('mot_nous'), eat, ...w('aliment_pomme')], 'fr'),
        'Nous mangeons une pomme.',
      );
      expect(
        sentenceText([...w('mot_nous'), eat, ...w('aliment_pomme')], 'ar'),
        'نحن نأكل تفاحة.',
      );
    });
  });
}
