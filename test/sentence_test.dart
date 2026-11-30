import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:autism_app/data/local/hive_adapters.dart';
import 'package:autism_app/data/local/local_cache.dart';
import 'package:autism_app/data/models/choice_board.dart';
import 'package:autism_app/data/models/pictogram.dart';
import 'package:autism_app/data/models/routine.dart';
import 'package:autism_app/data/models/sentence.dart';
import 'package:autism_app/data/pictograms_data.dart';
import 'package:autism_app/data/sentence_grammar.dart';
import 'package:autism_app/data/sentence_words.dart';
import 'package:autism_app/features/communication/sentence_state.dart';

Pictogram word(String id) =>
    [...sentenceWords, ...pictograms].firstWhere((p) => p.id == id);

void main() {
  group('rôles', () {
    test('mots de base, pictogrammes de base et catégories', () {
      expect(sentenceRoleOf(word('mot_je')), roleSubject);
      expect(sentenceRoleOf(word('mot_veux')), roleVerb);
      expect(sentenceRoleOf(word('manger')), roleVerb);
      expect(sentenceRoleOf(word('maison')), rolePlace);
      expect(sentenceRoleOf(word('aliment_pomme')), roleObject);
      expect(sentenceRoleOf(word('oui')), roleWord);
      const parentPhoto = Pictogram(
        id: 'p1',
        labelFr: 'mamie',
        labelAr: 'جدتي',
        image: 'assets/pictograms/maman.webp',
        category: 'personnes',
      );
      expect(sentenceRoleOf(parentPhoto), roleSubject);
    });
  });

  group('mots de l’app', () {
    test('les 15 mots de base sont là, aux ids uniques', () {
      final words = sentenceWords
          .where((p) => p.category == sentenceCategoryWords)
          .toList();
      expect(words, hasLength(15));
      final ids = sentenceWords.map((p) => p.id).toSet();
      expect(ids, hasLength(sentenceWords.length));
      for (final p in sentenceWords) {
        expect(p.labelFr, isNotEmpty);
        expect(p.labelAr, isNotEmpty);
        if (p.image.startsWith('assets/')) {
          expect(File(p.image).existsSync(), isTrue, reason: p.image);
        } else {
          expect(p.image, startsWith('https://static.arasaac.org/'));
        }
      }
    });

    test('un pictogramme de l’enfant garde la priorité', () {
      const withVoice = Pictogram(
        id: 'mot_je',
        labelFr: 'je',
        labelAr: 'أنا',
        image: 'assets/pictograms/maman.webp',
        category: sentenceCategoryWords,
        audioUrl: 'data:audio/mp4;base64,AAAA',
      );
      final all = withSentenceWords([withVoice]);
      expect(all.where((p) => p.id == 'mot_je'), hasLength(1));
      expect(all.firstWhere((p) => p.id == 'mot_je').hasVoice, isTrue);
    });
  });

  group('Sentence', () {
    final words = [word('mot_je'), word('mot_veux'), word('aliment_pomme')];

    test('relue depuis Firestore / Hive à l’identique', () {
      final sentence = Sentence.of(
        words,
        useCount: 3,
        favorite: true,
        lastUsed: DateTime(2026, 11, 28, 10),
      );
      final copy = Sentence.fromMap(sentence.toMap());
      expect(copy.pictogramIds, ['mot_je', 'mot_veux', 'aliment_pomme']);
      expect(copy.texteFr, 'Je veux une pomme.');
      expect(copy.useCount, 3);
      expect(copy.favorite, isTrue);
      expect(copy.lastUsed, DateTime(2026, 11, 28, 10));
      expect(copy.id, sentence.id);
    });

    test('la même phrase garde le même id', () {
      expect(Sentence.of(words).id, Sentence.of([...words]).id);
      expect(
        Sentence.of(words).id,
        isNot(Sentence.of(words.reversed.toList()).id),
      );
    });

    test('un pictogramme retiré du tableau est sauté', () {
      final sentence = Sentence.of(words);
      expect(sentence.resolve([words[0], words[2]]), [words[0], words[2]]);
    });
  });

  test('suggestions : les mots qui suivent le plus souvent', () {
    final sentences = [
      const Sentence(
        pictogramIds: ['je', 'veux', 'pomme'],
        texteFr: '',
        texteAr: '',
        useCount: 5,
      ),
      const Sentence(
        pictogramIds: ['je', 'veux', 'eau'],
        texteFr: '',
        texteAr: '',
        useCount: 2,
      ),
      const Sentence(
        pictogramIds: ['je', 'vais', 'ecole'],
        texteFr: '',
        texteAr: '',
        useCount: 1,
      ),
    ];
    expect(suggestNext(sentences, 'veux'), ['pomme', 'eau']);
    expect(suggestNext(sentences, 'je'), ['veux', 'vais']);
    expect(suggestNext(sentences, null), ['je']);
    expect(suggestNext(sentences, 'pomme'), isEmpty);
  });

  group('phrase en cours', () {
    test('ajouter, déplacer, retirer, 7 images au plus', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(sentenceProvider.notifier);
      notifier.add(word('mot_je'));
      notifier.add(word('aliment_pomme'));
      notifier.add(word('mot_veux'));
      notifier.move(2, 1);
      expect(container.read(sentenceProvider).map((p) => p.id), [
        'mot_je',
        'mot_veux',
        'aliment_pomme',
      ]);
      notifier.removeAt(0);
      notifier.removeLast();
      expect(container.read(sentenceProvider).map((p) => p.id), ['mot_veux']);
      for (var i = 0; i < 10; i++) {
        notifier.add(word('mot_encore'));
      }
      expect(container.read(sentenceProvider), hasLength(maxSentenceLength));
      expect(notifier.add(word('mot_fini')), isFalse);
      // Les mots de liaison ne comptent pas, et on peut changer un mot.
      notifier.replace([word('mot_je'), word('mot_mange')]);
      notifier.replaceAt(0, word('maman'), withSentenceWords(pictograms));
      expect(
        sentenceText(container.read(sentenceProvider), 'fr'),
        'Maman mange.',
      );
      notifier.clear();
      expect(container.read(sentenceProvider), isEmpty);
    });
  });

  test('choix préférés : du plus choisi au moins choisi', () {
    final date = DateTime(2026, 11, 28);
    ChoiceRecord c(String id) =>
        ChoiceRecord(id: id, boardId: 'b', pictogramId: id, date: date);
    final favorites = favoriteChoices([
      c('ballon'),
      c('tablette'),
      c('ballon'),
      c('livre'),
      c('ballon'),
      c('tablette'),
    ]);
    expect(favorites.map((e) => '${e.key}:${e.value}'), [
      'ballon:3',
      'tablette:2',
      'livre:1',
    ]);
    final board = ChoiceBoard.fromMap(
      'b',
      ChoiceBoard(
        id: 'b',
        optionIds: const ['ballon', 'livre'],
        createdAt: date,
      ).toMap(),
    );
    expect(board.optionIds, ['ballon', 'livre']);
    expect(board.isValid, isTrue);
    expect(board.copyWith(optionIds: const ['ballon']).isValid, isFalse);
  });

  test('« D’abord / Ensuite » : une tâche et 1 à 4 récompenses', () {
    final board = ChoiceBoard(
      id: 'd',
      firstId: 'devoirs',
      optionIds: const ['ballon'],
      createdAt: DateTime(2026, 11, 29),
    );
    expect(board.isFirstThen, isTrue);
    expect(board.isValid, isTrue);
    final copy = ChoiceBoard.fromMap('d', board.toMap());
    expect(copy.firstId, 'devoirs');
    // Sans récompense, ou « Je choisis » avec une seule option : refusé.
    expect(board.copyWith(optionIds: const []).isValid, isFalse);
    expect(
      ChoiceBoard.fromMap('b', {
        'options': ['ballon'],
      }).isValid,
      isFalse,
    );
  });

  test('les récompenses d’une routine sont relues depuis Firestore', () {
    const routine = Routine(
      id: 'r',
      name: 'Soir',
      moment: 'soir',
      steps: [],
      rewardIds: ['ballon', 'livre'],
    );
    expect(Routine.fromMap('r', routine.toMap()).rewardIds, [
      'ballon',
      'livre',
    ]);
    // Une ancienne routine, sans récompense.
    expect(Routine.fromMap('r', {'name': 'Soir'}).rewardIds, isEmpty);
  });

  group('cache Hive', () {
    late Directory dir;
    const cache = LocalCache();

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('sawti_sentence_test');
      Hive.init(dir.path);
      registerHiveAdapters();
      await LocalCache.openBoxes();
    });

    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    test('le rôle et les articles d’un pictogramme sont gardés', () async {
      await cache.write(LocalCache.pictogramsBox, 'lina', const [
        Pictogram(
          id: 'x',
          labelFr: 'crêpe',
          labelAr: 'فطيرة',
          image: 'assets/pictograms/manger.webp',
          category: sentenceCategoryFood,
          role: roleObject,
          articleFr: 'une',
          articleAr: 'ال',
        ),
      ]);
      await Hive.close();
      Hive.init(dir.path);
      await LocalCache.openBoxes();
      final picto = cache
          .read<Pictogram>(LocalCache.pictogramsBox, 'lina')
          .single;
      expect(picto.role, roleObject);
      expect(picto.articleFr, 'une');
      expect(picto.articleAr, 'ال');
    });

    test('les récompenses d’une routine sont gardées', () async {
      await cache.write(LocalCache.routinesBox, 'lina', const [
        Routine(
          id: 'r',
          name: 'Soir',
          moment: 'soir',
          steps: [],
          rewardIds: ['ballon'],
        ),
      ]);
      await Hive.close();
      Hive.init(dir.path);
      await LocalCache.openBoxes();
      expect(
        cache.read<Routine>(LocalCache.routinesBox, 'lina').single.rewardIds,
        ['ballon'],
      );
    });

    test('les phrases sont gardées comme des Map', () async {
      final sentence = Sentence.of([word('mot_je'), word('mot_veux')]);
      await cache.write(LocalCache.sentencesBox, 'lina', [sentence.toMap()]);
      await Hive.close();
      Hive.init(dir.path);
      await LocalCache.openBoxes();
      final maps = cache.read<Map<dynamic, dynamic>>(
        LocalCache.sentencesBox,
        'lina',
      );
      expect(Sentence.fromMap(maps.single).texteFr, 'Je veux.');
      await cache.removeChild('lina');
      expect(
        cache.read<Map<dynamic, dynamic>>(LocalCache.sentencesBox, 'lina'),
        isEmpty,
      );
    });
  });
}
