import 'dart:math';

import '../game_question.dart';
import '../game_rules.dart';
import '../game_strings.dart';

/// Image ARASAAC de 500 px (auteur Sergio Palao, licence CC BY-NC-SA),
/// gardée en cache sur l'appareil par PictogramImage.
String _arasaac(int id) =>
    'https://static.arasaac.org/pictograms/$id/${id}_500.png';

/// Une émotion du jeu. Son nom est dans les traductions :
/// `games.emotions.names.{id}`.
class Emotion {
  const Emotion(this.id, this.image);

  final String id;
  final String image;
}

/// Les 10 émotions du jeu.
final List<Emotion> emotions = [
  const Emotion('content', 'assets/pictograms/content.webp'),
  const Emotion('triste', 'assets/pictograms/triste.webp'),
  const Emotion('en_colere', 'assets/pictograms/en_colere.webp'),
  const Emotion('peur', 'assets/pictograms/peur.webp'),
  Emotion('surpris', _arasaac(35529)),
  Emotion('fatigue', _arasaac(35537)),
  Emotion('calme', _arasaac(31310)),
  Emotion('ennuye', _arasaac(35531)),
  Emotion('fier', _arasaac(31408)),
  Emotion('inquiet', _arasaac(30484)),
];

/// Une situation du niveau 3 : une image de scène et l'émotion attendue.
/// Le texte est dans les traductions : `games.emotions.situations.{id}`.
class EmotionSituation {
  const EmotionSituation(this.id, this.emotionId, this.image);

  final String id;
  final String emotionId;
  final String image;
}

/// Deux ou trois situations par émotion.
final List<EmotionSituation> emotionSituations = [
  EmotionSituation('cadeau', 'content', _arasaac(3149)),
  EmotionSituation('glace', 'content', _arasaac(2420)),
  EmotionSituation('gateau', 'triste', _arasaac(2502)),
  EmotionSituation('pluie', 'triste', _arasaac(3123)),
  EmotionSituation('jouet', 'en_colere', _arasaac(9813)),
  EmotionSituation('bonbon', 'en_colere', _arasaac(2686)),
  EmotionSituation('orage', 'peur', _arasaac(34892)),
  EmotionSituation('monstre', 'peur', _arasaac(11306)),
  EmotionSituation('anniversaire', 'surpris', _arasaac(3087)),
  EmotionSituation('chien', 'surpris', _arasaac(7202)),
  EmotionSituation('journee', 'fatigue', _arasaac(8513)),
  const EmotionSituation('soir', 'fatigue', 'assets/pictograms/pyjama.webp'),
  EmotionSituation('calin', 'content', _arasaac(4550)),
  EmotionSituation('tombe', 'triste', _arasaac(6067)),
  EmotionSituation('dispute', 'en_colere', _arasaac(34496)),
  EmotionSituation('araignee', 'peur', _arasaac(38275)),
  EmotionSituation('musique', 'calme', _arasaac(2746)),
  const EmotionSituation('bain', 'calme', 'assets/pictograms/bain.webp'),
  EmotionSituation('attendre', 'ennuye', _arasaac(36845)),
  const EmotionSituation('devoirs', 'ennuye', 'assets/pictograms/devoirs.webp'),
  EmotionSituation('medaille', 'fier', _arasaac(3128)),
  EmotionSituation('course', 'fier', _arasaac(10155)),
  EmotionSituation('perdu', 'inquiet', _arasaac(24779)),
  const EmotionSituation('maman', 'inquiet', 'assets/pictograms/maman.webp'),
];

/// Toutes les images en ligne du jeu, à mettre en cache à l'avance pour
/// jouer sans Internet.
List<String> get emotionNetworkImages => [
  for (final emotion in emotions)
    if (emotion.image.startsWith('http')) emotion.image,
  for (final situation in emotionSituations)
    if (situation.image.startsWith('http')) situation.image,
];

/// Les 10 questions d'une partie du jeu des émotions.
///
/// Niveaux 1 et 2 : « Montre-moi : content » avec 2 ou 3 émotions.
/// Niveau 3 : une situation (« Le gâteau est tombé… ») et 4 émotions.
/// Jamais deux fois de suite la même émotion (ou situation).
List<GameQuestion> buildEmotionQuestions({
  required int level,
  required GameStrings strings,
  required Random random,
}) {
  final choiceCount = GameRules.choicesForLevel(level);
  final byId = {for (final emotion in emotions) emotion.id: emotion};

  // Niveau 1 : les émotions les plus simples, bien différentes.
  final pool = level <= 1 ? emotions.take(6).toList() : emotions;

  List<GameChoice> choicesFor(String answerId) {
    final others = pool.where((e) => e.id != answerId).toList()
      ..shuffle(random);
    final picked = [byId[answerId]!, ...others.take(choiceCount - 1)]
      ..shuffle(random);
    return [for (final e in picked) GameChoice(id: e.id, image: e.image)];
  }

  if (level >= 3) {
    final situations = drawWithoutRepeat(
      emotionSituations,
      GameRules.questionsPerGame,
      random,
    );
    return [
      for (final situation in situations)
        GameQuestion(
          instruction: strings.get('emotions.situations.${situation.id}'),
          speech:
              '${strings.get('emotions.situations.${situation.id}')} '
              '${strings.get('emotions.how_feels')}',
          target: situation.image,
          choices: choicesFor(situation.emotionId),
          answerId: situation.emotionId,
        ),
    ];
  }

  final targets = drawWithoutRepeat(pool, GameRules.questionsPerGame, random);
  return [
    for (final emotion in targets)
      GameQuestion(
        instruction: strings.get('emotions.show_me', {
          'name': strings.get('emotions.names.${emotion.id}'),
        }),
        choices: choicesFor(emotion.id),
        answerId: emotion.id,
      ),
  ];
}
