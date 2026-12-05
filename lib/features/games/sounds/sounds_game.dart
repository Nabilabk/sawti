import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game_question.dart';
import '../game_rules.dart';
import '../game_strings.dart';

/// Un son du jeu des sons : son fichier (dans `assets/sounds/game/`), son
/// nom et son image ARASAAC (auteur : Sergio Palao, licence CC BY-NC-SA).
class SoundSeed {
  const SoundSeed(this.id, this.arasaac, {this.file});

  /// Aussi le nom du fichier et la clé du nom (`games.sounds.names.{id}`).
  final String id;
  final int arasaac;

  /// Un son déjà dans l'app ailleurs que dans [gameSoundsFolder].
  final String? file;

  String get image =>
      'https://static.arasaac.org/pictograms/$arasaac/${arasaac}_500.png';
}

/// Dossier des sons courts du jeu (libres de droits, voir CREDITS.md).
const String gameSoundsFolder = 'assets/sounds/game/';

/// Les sons du jeu. Seuls ceux dont le fichier est dans l'app sont joués.
const List<SoundSeed> soundSeeds = [
  SoundSeed('chien', 7202),
  SoundSeed('chat', 7114),
  SoundSeed('voiture', 2339),
  // La pluie du coin calme.
  SoundSeed('pluie', 3123, file: 'assets/sounds/rain.mp3'),
  SoundSeed('telephone', 26479),
  SoundSeed('eau', 37017),
  SoundSeed('vache', 2609),
  SoundSeed('mouton', 2489),
  SoundSeed('coq', 2404),
  SoundSeed('cheval', 2294),
  SoundSeed('oiseau', 2490),
  SoundSeed('canard', 28479),
  SoundSeed('train', 2603),
  SoundSeed('cloche', 5938),
  SoundSeed('bebe', 2275),
];

/// Il faut au moins 4 sons pour jouer (4 images au niveau 3).
const int minGameSounds = 4;

/// Les sons présents dans l'app, avec le chemin de leur fichier.
final gameSoundsProvider =
    FutureProvider<List<({SoundSeed seed, String file})>>((ref) async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return availableSounds(manifest.listAssets());
    });

/// Les sons de [soundSeeds] dont un fichier (`.mp3`, `.ogg`, `.wav`…) est
/// dans [assets].
List<({SoundSeed seed, String file})> availableSounds(Iterable<String> assets) {
  final byName = <String, String>{};
  for (final asset in assets) {
    if (!asset.startsWith(gameSoundsFolder)) continue;
    final name = asset.substring(gameSoundsFolder.length);
    final dot = name.lastIndexOf('.');
    if (dot > 0) byName[name.substring(0, dot)] = asset;
  }
  return [
    for (final seed in soundSeeds)
      if (byName[seed.id] ?? _existing(seed, assets) case final file?)
        (seed: seed, file: file),
  ];
}

String? _existing(SoundSeed seed, Iterable<String> assets) {
  final file = seed.file;
  return file != null && assets.contains(file) ? file : null;
}

/// Les 10 questions du jeu des sons : un son est joué, l'enfant touche son
/// image parmi 2 (niveau 1), 3 ou 4 (niveau 3).
List<GameQuestion> buildSoundQuestions({
  required int level,
  required List<({SoundSeed seed, String file})> sounds,
  required GameStrings strings,
  required Random random,
}) {
  if (sounds.length < minGameSounds) return const [];
  final choiceCount = GameRules.choicesForLevel(level);
  return [
    for (final answer in drawWithoutRepeat(
      sounds,
      GameRules.questionsPerGame,
      random,
    ))
      GameQuestion(
        instruction: strings.get('sounds.instruction'),
        targetSound: answer.file,
        choices: [
          for (final choice in ([
            answer,
            ...([...sounds]
                  ..remove(answer)
                  ..shuffle(random))
                .take(choiceCount - 1),
          ]..shuffle(random)))
            GameChoice(
              id: choice.seed.id,
              image: choice.seed.image,
              label: strings.get('sounds.names.${choice.seed.id}'),
            ),
        ],
        answerId: answer.seed.id,
      ),
  ];
}
