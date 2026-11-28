import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/child_profile.dart';
import '../../data/repositories/child_repository.dart';

/// La couleur préférée de l'enfant actif, ou `null` s'il n'en a pas.
/// Elle change dès que le parent l'enregistre (Firestore met à jour
/// l'enfant actif, et l'app se recolore aussitôt).
final childThemeProvider = Provider<Color?>((ref) {
  final key = ref.watch(
    selectedChildProvider.select((child) => child?.favoriteColor ?? ''),
  );
  // Une des 5 couleurs proposées, ou une couleur libre (#RRGGBB).
  return colorFromProfile(key);
});
