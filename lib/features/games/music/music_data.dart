import 'dart:math';

import 'package:flutter/material.dart';

import '../game_rules.dart';

/// Les 8 notes, de do à do (lames du xylophone, touches du piano, trous
/// de la flûte) : chaque note garde sa couleur d'un instrument à l'autre.
/// Sons créés par `tool/make_sensory_assets.py`.
enum XyloNote {
  doBas('do', Color(0xFFE5534B)),
  re('re', Color(0xFFF28C38)),
  mi('mi', Color(0xFFF5C33B)),
  fa('fa', Color(0xFF6CC070)),
  sol('sol', Color(0xFF3FB6A8)),
  la('la', Color(0xFF4A90D9)),
  si('si', Color(0xFF7E68C9)),
  doHaut('do_aigu', Color(0xFFE069A6));

  const XyloNote(this.file, this.color);

  final String file;
  final Color color;

  /// Le son de cette note au xylophone.
  String get asset => Instrument.xylophone.asset(index);

  /// Clé du nom de la note (module `games`).
  String get nameKey => 'music.notes.$file';
}

/// Les percussions : quatre sons, quatre couleurs.
enum Percussion {
  tambour(Color(0xFFE5534B)),
  tambourin(Color(0xFFF5C33B)),
  maracas(Color(0xFF6CC070)),
  triangle(Color(0xFF4A90D9));

  const Percussion(this.color);

  final Color color;

  String get asset => 'assets/sounds/percussion/$name.wav';

  /// Clé du nom (module `games`).
  String get nameKey => 'music.percussion.$name';
}

/// L'instrument choisi par l'enfant.
enum Instrument {
  xylophone('xylo', Icons.align_vertical_bottom_rounded),
  piano('piano', Icons.piano_rounded),
  flute('flute', Icons.air_rounded),
  percussion('percussion', Icons.album_rounded);

  const Instrument(this.folder, this.icon);

  final String folder;
  final IconData icon;

  /// Les percussions ne jouent pas de mélodie (pas de comptines).
  bool get melodic => this != percussion;

  /// Nombre de sons : 8 notes, ou 4 percussions.
  int get soundCount =>
      melodic ? XyloNote.values.length : Percussion.values.length;

  /// Le son n° [index] de l'instrument.
  String asset(int index) => melodic
      ? 'assets/sounds/$folder/${XyloNote.values[index].file}.wav'
      : Percussion.values[index].asset;

  /// Clé du nom (module `games`).
  String get labelKey => 'music.instruments.$name';
}

/// Une comptine (domaine public), note par note : l'enfant touche
/// n'importe quelle lame et la mélodie avance d'une note.
class Melody {
  const Melody(this.id, this.notes);

  final String id;

  /// Indices dans [XyloNote.values].
  final List<int> notes;

  /// Clé du titre (module `games`).
  String get titleKey => 'music.melodies.$id';
}

const List<Melody> melodies = [
  Melody('frere_jacques', [
    0, 1, 2, 0, 0, 1, 2, 0, //
    2, 3, 4, 2, 3, 4, //
    4, 5, 4, 3, 2, 0, 4, 5, 4, 3, 2, 0, //
    0, 4, 0, 0, 4, 0,
  ]),
  Melody('clair_de_lune', [
    0, 0, 0, 1, 2, 1, 0, 2, 1, 1, 0, //
    0, 0, 0, 1, 2, 1, 0, 2, 1, 1, 0,
  ]),
  Melody('vous_dirai_je', [
    0, 0, 4, 4, 5, 5, 4, 3, 3, 2, 2, 1, 1, 0, //
    4, 4, 3, 3, 2, 2, 1, 4, 4, 3, 3, 2, 2, 1, //
    0, 0, 4, 4, 5, 5, 4, 3, 3, 2, 2, 1, 1, 0,
  ]),
];

/// Nombre de séries jouées dans une partie de « Répète après moi ».
const int repeatRoundsPerGame = 5;

/// Notes à rejouer par série : 2 au niveau 1, 3 au niveau 2, 4 au niveau 3.
int repeatLengthForLevel(int level) => level.clamp(1, GameRules.maxLevel) + 1;

/// Temps entre deux notes jouées par l'app.
Duration repeatTempoForLevel(int level) => Duration(
  milliseconds: 750 - 100 * (level.clamp(1, GameRules.maxLevel) - 1),
);

/// Les séries d'une partie de « Répète après moi » ([soundCount] sons :
/// 8 notes, ou 4 percussions pour « Répète le rythme ») : jamais deux fois
/// le même son de suite, pour que l'enfant voie bien chacun s'allumer.
List<List<int>> buildRepeatRounds({
  required int level,
  required Random random,
  int soundCount = 8,
}) {
  final length = repeatLengthForLevel(level);
  return [
    for (var r = 0; r < repeatRoundsPerGame; r++)
      () {
        final notes = <int>[];
        while (notes.length < length) {
          final note = random.nextInt(soundCount);
          if (notes.isEmpty || notes.last != note) notes.add(note);
        }
        return notes;
      }(),
  ];
}
