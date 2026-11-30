import 'package:flutter/material.dart';

import '../../data/models/mood.dart';

/// L'image et la couleur douce de chaque humeur (la même image que dans
/// « Comment je me sens ? »). L'image et le nom portent le sens ; la
/// couleur n'est qu'un repère en plus.
const Map<String, ({String image, Color color})> moodLooks = {
  moodContent: (
    image: 'assets/pictograms/content.webp',
    color: Color(0xFF1BAF7A),
  ),
  moodTriste: (
    image: 'assets/pictograms/triste.webp',
    color: Color(0xFF2A78D6),
  ),
  moodColere: (
    image: 'assets/pictograms/en_colere.webp',
    color: Color(0xFFE34948),
  ),
  moodPeur: (image: 'assets/pictograms/peur.webp', color: Color(0xFF6250D6)),
  moodFatigue: (
    image: 'assets/pictograms/dormir.webp',
    color: Color(0xFFEDA100),
  ),
};
