import '../models/pictogram.dart';
import '../sentence_words.dart';
import 'base_pictograms.dart';

/// Un message prêt à l'emploi : ses textes et ses pictogrammes.
class QuickMessage {
  const QuickMessage({
    required this.id,
    required this.textFr,
    required this.textAr,
    required this.pictogramIds,
  });

  final String id;
  final String textFr;
  final String textAr;
  final List<String> pictogramIds;

  List<Pictogram> get pictograms => [
    for (final id in pictogramIds) ?messagePictogram(id),
  ];
}

/// Catégorie des images fournies seulement pour les messages.
const String messageCategory = 'messages';

/// Images de l'app utiles dans un message, absentes du tableau de l'enfant.
const List<Pictogram> messageWords = [
  Pictogram(
    id: 'message_bravo',
    labelFr: 'bravo',
    labelAr: 'أحسنت',
    image: 'assets/stickers/etoile.webp',
    category: messageCategory,
  ),
  Pictogram(
    id: 'message_amour',
    labelFr: "je t'aime",
    labelAr: 'أحبك',
    image: 'assets/stickers/coeur.webp',
    category: messageCategory,
  ),
  Pictogram(
    id: 'message_calin',
    labelFr: 'câlin',
    labelAr: 'عناق',
    image: 'assets/pictograms/calin.webp',
    category: messageCategory,
  ),
  Pictogram(
    id: 'message_attendre',
    labelFr: 'attendre',
    labelAr: 'انتظر',
    image: 'assets/pictograms/pause.webp',
    category: messageCategory,
  ),
];

/// Les 8 messages rapides de l'espace parent.
const List<QuickMessage> quickMessages = [
  QuickMessage(
    id: 'arrive',
    textFr: "J'arrive !",
    textAr: 'أنا قادم!',
    pictogramIds: ['mot_vais', 'maison'],
  ),
  QuickMessage(
    id: 'manger',
    textFr: "C'est l'heure de manger.",
    textAr: 'حان وقت الأكل.',
    pictogramIds: ['manger'],
  ),
  QuickMessage(
    id: 'bravo',
    textFr: 'Bravo !',
    textAr: 'أحسنت!',
    pictogramIds: ['message_bravo', 'content'],
  ),
  QuickMessage(
    id: 'aime',
    textFr: "Je t'aime.",
    textAr: 'أحبك.',
    pictogramIds: ['message_amour', 'message_calin'],
  ),
  QuickMessage(
    id: 'sortir',
    textFr: 'On va sortir.',
    textAr: 'سنخرج.',
    pictogramIds: ['chaussures', 'activite_voiture'],
  ),
  QuickMessage(
    id: 'rentrer',
    textFr: 'On rentre à la maison.',
    textAr: 'سنعود إلى المنزل.',
    pictogramIds: ['activite_voiture', 'maison'],
  ),
  QuickMessage(
    id: 'attendre',
    textFr: 'Attends un petit peu.',
    textAr: 'انتظر قليلا.',
    pictogramIds: ['message_attendre'],
  ),
  QuickMessage(
    id: 'dormir',
    textFr: "C'est l'heure de dormir.",
    textAr: 'حان وقت النوم.',
    pictogramIds: ['pyjama', 'dormir'],
  ),
];

/// Le pictogramme de l'app qui a cet [id], ou `null`.
Pictogram? messagePictogram(String id) {
  for (final list in [messageWords, basePictograms, sentenceWords]) {
    for (final pictogram in list) {
      if (pictogram.id == id) return pictogram;
    }
  }
  return null;
}
