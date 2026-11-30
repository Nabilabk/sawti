import 'package:flutter_test/flutter_test.dart';

import 'package:autism_app/data/models/choice_board.dart';
import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/models/shared_template.dart';
import 'package:autism_app/data/models/story.dart';

const _arasaac = Pictogram(
  id: 'brosse',
  labelFr: 'se brosser les dents',
  labelAr: 'تنظيف الأسنان',
  image: 'https://static.arasaac.org/pictograms/2326/2326_500.png',
  category: 'ma-categorie',
  audioUrl: 'data:audio/mp4;base64,AAAA',
);
const _asset = Pictogram(
  id: 'manger',
  labelFr: 'manger',
  labelAr: 'أكل',
  image: 'assets/pictograms/manger.webp',
  category: 'besoins',
);
const _photo = Pictogram(
  id: 'maison',
  labelFr: 'maison',
  labelAr: 'منزل',
  image: 'data:image/jpeg;base64,AAAA',
  category: 'lieux',
);

final _byId = {
  for (final p in [_arasaac, _asset, _photo]) p.id: p,
};

void main() {
  test("seules les images ARASAAC et de l'app sont partageables", () {
    expect(isShareableImage(_arasaac.image), isTrue);
    expect(isShareableImage(_asset.image), isTrue);
    expect(isShareableImage(_photo.image), isFalse);
    expect(isShareableImage('https://example.com/a.png'), isFalse);
    expect(isShareableImage('https://arasaac.org.evil.com/a.png'), isFalse);
  });

  test('routine : photos retirées, ni voix ni catégorie personnelle', () {
    const routine = Routine(
      id: 'r1',
      name: 'Matin',
      moment: 'matin',
      steps: [
        RoutineStep(pictogramId: 'brosse', durationMinutes: 3),
        RoutineStep(pictogramId: 'maison', durationMinutes: 2),
        RoutineStep(pictogramId: 'manger', durationMinutes: 10),
      ],
    );
    final draft = SharedTemplate.fromRoutine(
      routine,
      _byId,
      auteurId: 'u1',
      titreFr: 'Matin',
      titreAr: '',
    );
    expect(draft.skipped, 1);
    final template = draft.template;
    expect(template.isValid, isTrue);
    expect(template.images, [_arasaac.image, _asset.image]);
    final first = template.pictograms.first;
    expect(first.audioUrl, isEmpty);
    expect(first.category, 'activités');

    final copy = template.toRoutine('Matin');
    expect(copy.item.id, isEmpty);
    expect(copy.item.moment, 'matin');
    expect([for (final s in copy.item.steps) s.durationMinutes], [3, 10]);
    expect([for (final p in copy.pictograms) p.id], ['brosse', 'manger']);
  });

  test('histoire : pages en photo et voix retirées', () {
    final story = Story(
      id: 's1',
      titreFr: 'Chez le médecin',
      titreAr: 'عند الطبيب',
      creeLe: DateTime(2026, 11, 30),
      pages: [
        StoryPage(
          image: _arasaac.image,
          texteFr: 'Je vais chez le médecin.',
          texteAr: 'أذهب إلى الطبيب.',
          audioUrl: 'data:audio/mp4;base64,AAAA',
        ),
        StoryPage(image: _photo.image, texteFr: 'Moi', texteAr: 'أنا'),
      ],
    );
    final draft = SharedTemplate.fromStory(story, auteurId: 'u1');
    expect(draft.skipped, 1);
    final copy = draft.template.toStory();
    expect(copy.pages, hasLength(1));
    expect(copy.pages.single.audioUrl, isEmpty);
    expect(copy.modeleId, startsWith(SharedTemplate.libraryOriginPrefix));
  });

  test("D'abord / Ensuite : une tâche en photo rend le modèle invalide", () {
    final board = ChoiceBoard(
      id: 'b1',
      firstId: 'maison',
      optionIds: const ['manger'],
      createdAt: DateTime(2026, 11, 30),
    );
    final draft = SharedTemplate.fromFirstThen(
      board,
      _byId,
      auteurId: 'u1',
      titreFr: 'maison',
      titreAr: '',
    );
    expect(draft.template.hasContent, isFalse);

    final ok = SharedTemplate.fromFirstThen(
      board,
      {..._byId, 'maison': _asset},
      auteurId: 'u1',
      titreFr: 'manger',
      titreAr: '',
    );
    expect(ok.template.isValid, isTrue);
    expect(ok.template.toFirstThen().item.optionIds, ['manger']);
  });

  test('un titre est obligatoire', () {
    final draft = SharedTemplate.fromStory(
      Story(
        id: '',
        titreFr: '',
        titreAr: '',
        creeLe: DateTime(2026),
        pages: [StoryPage(image: _asset.image, texteFr: 'a', texteAr: 'b')],
      ),
      auteurId: 'u1',
    );
    expect(draft.template.hasContent, isTrue);
    expect(draft.template.isValid, isFalse);
    expect(draft.template.withTitles(' Repas ', '').isValid, isTrue);
  });
}
