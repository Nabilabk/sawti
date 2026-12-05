import 'dart:math';

import '../../../data/models/pictogram.dart';
import '../../../data/models/sentence.dart';
import '../../../data/seed/sentences.dart';
import '../../../data/sentence_grammar.dart';
import '../../../data/sentence_words.dart';
import 'sequence_game.dart';

/// Phrases à reconstruire par partie de « Range les mots ».
const int wordRoundsPerGame = 3;

/// Nombre de mots accepté à chaque niveau : 3, 4, puis 5 ou 6.
bool wordCountFitsLevel(int count, int level) => switch (level) {
  <= 1 => count == 3,
  2 => count == 4,
  _ => count == 5 || count == 6,
};

/// Les phrases d'une partie de « Range les mots » en [language] : d'abord
/// les phrases favorites de l'enfant et celles du parent, puis les phrases
/// de base. Au niveau 1, le premier mot est déjà en place.
List<SequenceRound> buildWordRounds({
  required int level,
  required String language,
  required List<Pictogram> available,
  required Random random,
  List<Sentence> sentences = const [],
}) {
  final byId = {for (final p in available) p.id: p};
  List<Pictogram>? resolve(List<String> ids) {
    final words = [for (final id in ids) byId[id]];
    if (words.any((w) => w == null)) return null;
    return words.cast<Pictogram>();
  }

  final own = [
    for (final s in sentences)
      if (s.favorite || s.fromParent) ?resolve(s.pictogramIds),
  ]..shuffle(random);
  final base = [for (final ids in baseSentences) ?resolve(ids)]
    ..shuffle(random);

  final chosen = <List<Pictogram>>[];
  final seen = <String>{};
  for (final words in [...own, ...base]) {
    if (chosen.length == wordRoundsPerGame) break;
    if (!wordCountFitsLevel(words.length, level)) continue;
    // La même phrase (favorite et du parent) une seule fois.
    if (!seen.add(Sentence.idFor([for (final w in words) w.id]))) continue;
    if (sentenceText(words, language).isEmpty) continue;
    chosen.add(words);
  }
  return [
    for (final words in chosen) wordRound(words, language, random, level),
  ];
}

/// Une phrase à reconstruire : chaque image avec son mot tel qu'il est dans
/// la phrase (« une pomme », « j' »).
SequenceRound wordRound(
  List<Pictogram> words,
  String language,
  Random random,
  int level,
) {
  final tokens = sentenceTokens(words, language);
  final sentence = sentenceText(words, language);
  final fixed = level <= 1 ? 1 : 0;
  final loose = shuffledOrder(words.length - fixed, random);
  return SequenceRound(
    nameFr: sentenceText(words, 'fr'),
    nameAr: sentenceText(words, 'ar'),
    steps: words,
    words: [
      for (final (i, word) in words.indexed)
        i < tokens.length && tokens[i].isNotEmpty
            ? tokens[i]
            : language == 'ar'
            ? word.labelAr
            : word.labelFr,
    ],
    roles: [for (final word in words) sentenceRoleOf(word)],
    sentence: sentence,
    fixed: fixed,
    tray: [for (final i in loose) i + fixed],
  );
}
