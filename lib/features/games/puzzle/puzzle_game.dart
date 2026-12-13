import 'dart:convert';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import '../../../core/pictogram_image.dart';
import '../../../data/child_profile.dart';
import '../../../data/models/child.dart';
import '../../../data/models/pictogram.dart';
import '../game_rules.dart';

/// Une image à reconstituer : une photo ajoutée par le parent, la photo
/// ou l'avatar de l'enfant, ou un pictogramme.
class PuzzleImage {
  const PuzzleImage({
    required this.image,
    required this.nameFr,
    required this.nameAr,
    this.isPhoto = false,
    this.isMe = false,
  });

  /// Chemin `assets/...`, photo `data:...` ou adresse `https://...`.
  final String image;
  final String nameFr;
  final String nameAr;

  /// Une vraie photo (elle remplit tout le cadre).
  final bool isPhoto;

  /// La photo ou l'avatar de l'enfant : « C'est toi ! ».
  final bool isMe;

  String name(String language) => language == 'ar' ? nameAr : nameFr;
}

/// Les images proposées : d'abord celles de l'enfant (sa photo, son
/// avatar), puis les photos ajoutées par le parent, puis les pictogrammes
/// (sans Internet pour ceux de l'app). Une même image n'est proposée
/// qu'une fois.
List<PuzzleImage> puzzleImages({
  required Child? child,
  required List<Pictogram> pictograms,
}) {
  final seen = <String>{};
  final result = <PuzzleImage>[];
  void add(PuzzleImage image) {
    if (image.image.isEmpty || !seen.add(image.image)) return;
    result.add(image);
  }

  if (child != null) {
    for (final picture in [child.photo, child.avatar]) {
      if (picture.startsWith('data:image') || picture.startsWith('https://')) {
        add(
          PuzzleImage(
            image: picture,
            nameFr: child.firstName,
            nameAr: child.firstName,
            isPhoto: true,
            isMe: true,
          ),
        );
      }
    }
    if (isAvatar(child.avatar)) {
      add(
        PuzzleImage(
          image: avatarAsset(child.avatar),
          nameFr: child.firstName,
          nameAr: child.firstName,
          isMe: true,
        ),
      );
    }
  }
  for (final pictogram in pictograms) {
    if (pictogram.image.startsWith('data:image')) {
      add(
        PuzzleImage(
          image: pictogram.image,
          nameFr: pictogram.labelFr,
          nameAr: pictogram.labelAr,
          isPhoto: true,
        ),
      );
    }
  }
  for (final pictogram in pictograms) {
    if (pictogram.image.startsWith('assets/')) {
      add(
        PuzzleImage(
          image: pictogram.image,
          nameFr: pictogram.labelFr,
          nameAr: pictogram.labelAr,
        ),
      );
    }
  }
  return result;
}

/// Les puzzles d'une partie, en nombre de pièces : 2 puis 4 au niveau 1,
/// 6 au niveau 2, 9 au niveau 3.
List<int> puzzlePiecesForLevel(int level) =>
    switch (level.clamp(1, GameRules.maxLevel)) {
      1 => const [2, 4],
      2 => const [6],
      _ => const [9],
    };

/// Colonnes et lignes d'un puzzle de [pieces] pièces carrées.
({int cols, int rows}) puzzleGrid(int pieces) => switch (pieces) {
  2 => (cols: 2, rows: 1),
  4 => (cols: 2, rows: 2),
  6 => (cols: 3, rows: 2),
  9 => (cols: 3, rows: 3),
  _ => (cols: sqrt(pieces).ceil(), rows: (pieces / sqrt(pieces).ceil()).ceil()),
};

/// Score sur 10 : chaque pièce posée sur une mauvaise place enlève un
/// point.
int puzzleScore(int mistakes) => (GameRules.questionsPerGame - mistakes).clamp(
  0,
  GameRules.questionsPerGame,
);

/// Où tout se place à l'écran : le cadre au milieu, les pièces mélangées
/// de chaque côté (à gauche et à droite sur un écran large, en haut et en
/// bas sinon).
class PuzzleLayout {
  const PuzzleLayout({
    required this.piece,
    required this.frame,
    required this.homes,
  });

  /// Taille d'une pièce (carrée).
  final double piece;

  /// Le cadre où l'image se reconstitue.
  final Rect frame;

  /// Place de départ de chaque pièce mélangée (coin en haut à gauche).
  final List<Offset> homes;

  /// Le coin en haut à gauche de la place de la pièce [index] dans le
  /// cadre ([cols] colonnes).
  Offset slot(int index, int cols) =>
      frame.topLeft.translate((index % cols) * piece, (index ~/ cols) * piece);

  /// La plus grande taille de pièce où le cadre et toutes les pièces
  /// tiennent dans [area].
  static PuzzleLayout compute(
    Size area, {
    required int cols,
    required int rows,
    double gap = 12,
  }) {
    final count = cols * rows;
    PuzzleLayout? best;
    for (final wide in const [true, false]) {
      final layout = _fit(area, cols, rows, count, gap, wide: wide);
      if (layout != null && (best == null || layout.piece > best.piece)) {
        best = layout;
      }
    }
    return best ??
        // Écran minuscule : tout au même endroit, mais rien ne plante.
        PuzzleLayout(
          piece: 24,
          frame: Offset.zero & Size(cols * 24.0, rows * 24.0),
          homes: List.filled(count, Offset.zero),
        );
  }

  static PuzzleLayout? _fit(
    Size area,
    int cols,
    int rows,
    int count,
    double gap, {
    required bool wide,
  }) {
    final half = (count / 2).ceil();
    for (
      var s = min(area.width / cols, area.height / rows).floorToDouble();
      s >= 24;
      s -= 2
    ) {
      final frameSize = Size(cols * s, rows * s);
      // Place de chaque côté du cadre, et pièces qui y tiennent.
      final side = wide
          ? (area.width - frameSize.width - 2 * gap) / 2
          : (area.height - frameSize.height - 2 * gap) / 2;
      final across = wide ? area.height : area.width;
      final perLine = ((across + gap) / (s + gap)).floor();
      final lines = ((side + gap) / (s + gap)).floor();
      if (side < s || perLine < 1 || lines < 1 || perLine * lines < half) {
        continue;
      }
      final frame =
          Offset(
            (area.width - frameSize.width) / 2,
            (area.height - frameSize.height) / 2,
          ) &
          frameSize;
      final homes = <Offset>[];
      for (final (tray, n) in [(0, half), (1, count - half)]) {
        final used = min(n, perLine);
        final lineCount = (n / used).ceil();
        final block = lineCount * s + (lineCount - 1) * gap;
        final span = used * s + (used - 1) * gap;
        // Les pièces sont serrées contre le cadre.
        final start = tray == 0
            ? (wide ? frame.left : frame.top) - gap - block
            : (wide ? frame.right : frame.bottom) + gap;
        final cross = (across - span) / 2;
        for (var j = 0; j < n; j++) {
          final line = j ~/ used;
          final pos = j % used;
          final a = start + line * (s + gap);
          final b = cross + pos * (s + gap);
          homes.add(wide ? Offset(a, b) : Offset(b, a));
        }
      }
      return PuzzleLayout(piece: s, frame: frame, homes: homes);
    }
    return null;
  }
}

/// L'image décodée une seule fois pour toutes les pièces.
ImageProvider puzzleImageProvider(String image) {
  if (image.startsWith('data:')) {
    return MemoryImage(base64Decode(image.substring(image.indexOf(',') + 1)));
  }
  if (image.startsWith('http')) return CachedNetworkImageProvider(image);
  return AssetImage(assetImagePath(image));
}
