import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/progress.dart';
import '../../data/models/sentence.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/sentence_repository.dart';
import '../../data/sentence_grammar.dart';
import '../../data/sentence_words.dart';
import '../settings/settings_provider.dart';

/// Tous les pictogrammes utilisables dans une phrase : ceux de l'enfant,
/// puis les mots de base, aliments et activités fournis par l'app.
///
/// Vide sans enfant (parent pas connecté), comme les autres espaces.
final allPictogramsProvider = Provider<List<Pictogram>>((ref) {
  final childId = ref.watch(selectedChildProvider.select((c) => c?.id));
  if (childId == null) return const [];
  final own = ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
  return withSentenceWords(own);
});

/// La phrase en cours : une liste ordonnée de pictogrammes (7 au plus).
class SentenceNotifier extends Notifier<List<Pictogram>> {
  @override
  List<Pictogram> build() {
    // Un autre enfant, ou le parent se déconnecte : la phrase repart à vide.
    ref.watch(selectedChildProvider.select((child) => child?.id));
    return const [];
  }

  /// Ajoute [pictogram] à la fin. Renvoie `false` si la phrase est pleine
  /// (les mots de liaison ne comptent pas).
  bool add(Pictogram pictogram) {
    if (_wordCount(state) >= maxSentenceLength) return false;
    state = [...state, pictogram];
    return true;
  }

  static int _wordCount(List<Pictogram> words) =>
      words.where((w) => wordKindOf(w) != WordKind.link).length;

  void removeLast() {
    if (state.isEmpty) return;
    state = state.sublist(0, state.length - 1);
  }

  void removeAt(int index) {
    if (index < 0 || index >= state.length) return;
    state = [...state]..removeAt(index);
  }

  /// Déplace un pictogramme (glisser-déposer dans la barre).
  void move(int oldIndex, int newIndex) {
    if (oldIndex == newIndex) return;
    final list = [...state];
    list.insert(newIndex, list.removeAt(oldIndex));
    state = list;
  }

  /// Remplace la phrase (une phrase favorite touchée).
  void replace(List<Pictogram> pictograms) => state = [...pictograms];

  /// Change le mot [index] (une autre personne, une autre action) : les
  /// mots suivants qui ne vont plus sont retirés.
  void replaceAt(int index, Pictogram pictogram, List<Pictogram> available) {
    if (index < 0 || index >= state.length) return;
    final list = [...state]..[index] = pictogram;
    state = validPrefix(list, available, from: index + 1);
  }

  void clear() => state = const [];
}

/// La phrase que l'enfant construit dans « Parler ».
final sentenceProvider = NotifierProvider<SentenceNotifier, List<Pictogram>>(
  SentenceNotifier.new,
);

/// La phrase que le parent prépare (« Phrases prêtes »).
final parentSentenceDraftProvider =
    NotifierProvider<SentenceNotifier, List<Pictogram>>(SentenceNotifier.new);

/// Lit une phrase en entier.
///
/// Si aucun mot n'a de voix enregistrée, la synthèse vocale dit la phrase
/// d'un seul trait (plus naturel). Sinon chaque mot est dit à son tour :
/// la voix du parent quand elle existe, la synthèse vocale pour les autres.
/// [onWord] reçoit l'index du mot dit (pour l'agrandir), puis `null` à la
/// fin. [isCancelled] arrête la lecture (écran fermé, nouvelle lecture).
Future<void> readSentence({
  required VoicePlayer player,
  required TtsService tts,
  required bool soundOn,
  required List<Pictogram> words,
  required String language,
  required void Function(int? index) onWord,
  required bool Function() isCancelled,
}) async {
  if (words.isEmpty) return;
  final tokens = sentenceTokens(words, language);
  // Son coupé : on montre quand même les mots un par un.
  const minWordTime = Duration(milliseconds: 450);

  if (!words.any((w) => w.hasVoice)) {
    if (soundOn) {
      unawaited(tts.speak(sentenceText(words, language), language));
    }
    // La synthèse ne dit pas quel mot elle lit : on avance au rythme
    // approximatif de la voix (environ 80 ms par lettre).
    for (var i = 0; i < words.length; i++) {
      if (isCancelled()) return;
      onWord(i);
      final ms = 250 + tokens[i].length * 80;
      await Future<void>.delayed(
        ms < minWordTime.inMilliseconds
            ? minWordTime
            : Duration(milliseconds: ms),
      );
    }
    await player.waitUntilDone();
  } else {
    for (var i = 0; i < words.length; i++) {
      if (isCancelled()) return;
      onWord(i);
      final word = words[i];
      final started = DateTime.now();
      if (!(word.hasVoice && await player.play(word.audioUrl))) {
        // Vide : le mot est collé au suivant (« معي »).
        if (tokens[i].isNotEmpty) await tts.speak(tokens[i], language);
      }
      await player.waitUntilDone();
      final spent = DateTime.now().difference(started);
      if (spent < minWordTime) await Future<void>.delayed(minWordTime - spent);
    }
  }
  if (!isCancelled()) onWord(null);
}

/// Enregistre une phrase lue : +1 utilisation (pour « Mes phrases » et les
/// suggestions) et une activité `phrase` dans les progrès (sans étoile).
/// Sans parent connecté ou sans enfant : rien.
Future<void> recordSentenceRead(Ref ref, List<Pictogram> words) async {
  final child = ref.read(selectedChildProvider);
  if (child == null || words.isEmpty) return;
  final sentence = Sentence.of(words);
  final known = (ref.read(sentencesProvider).value ?? const <Sentence>[])
      .where((s) => s.id == sentence.id)
      .firstOrNull;
  try {
    await ref
        .read(sentenceRepositoryProvider)
        ?.recordUse(child.id, sentence, known: known);
    await ref
        .read(progressRepositoryProvider)
        ?.record(
          childId: child.id,
          type: progressTypeSentence,
          name: sentence.texteFr,
          stars: 0,
          score: words.length,
        );
  } catch (error) {
    debugPrint('Phrase non enregistrée : $error');
  }
}

/// Lit la phrase et l'enregistre ; à appeler depuis l'écran.
final sentenceActionsProvider = Provider<SentenceActions>(SentenceActions.new);

class SentenceActions {
  SentenceActions(this._ref);

  final Ref _ref;

  /// Change à chaque lecture : une lecture plus ancienne s'arrête.
  int _token = 0;

  void cancel() => _token++;

  Future<void> read(
    List<Pictogram> words,
    String language,
    void Function(int? index) onWord, {
    bool record = true,
  }) async {
    final token = ++_token;
    final player = _ref.read(voicePlayerProvider);
    await player.stop();
    if (record) unawaited(recordSentenceRead(_ref, words));
    await readSentence(
      player: player,
      tts: _ref.read(ttsServiceProvider),
      soundOn: _ref.read(settingsProvider).sonActive,
      words: words,
      language: language,
      onWord: onWord,
      isCancelled: () => token != _token,
    );
  }
}
