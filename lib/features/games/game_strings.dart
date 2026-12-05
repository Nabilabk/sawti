import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Les textes du module `games` dans la langue de l'ENFANT (pas forcément
/// celle de l'app) : la consigne est lue en français ou en arabe selon la
/// langue choisie dans son profil. Les textes viennent des mêmes fichiers
/// de traduction que le reste de l'app.
class GameStrings {
  const GameStrings(this.language, this._data);

  /// `fr` ou `ar`.
  final String language;
  final Map<String, dynamic> _data;

  /// Le texte de [key] (par exemple `emotions.show_me`), avec les `{nom}`
  /// remplacés par [args]. Renvoie [key] s'il n'existe pas.
  String get(String key, [Map<String, String> args = const {}]) {
    dynamic value = _data;
    for (final part in key.split('.')) {
      if (value is Map<String, dynamic> && value.containsKey(part)) {
        value = value[part];
      } else {
        return key;
      }
    }
    if (value is! String) return key;
    var text = value;
    args.forEach((name, arg) => text = text.replaceAll('{$name}', arg));
    return text;
  }

  /// La liste de textes [key] (vide si elle n'existe pas).
  List<String> list(String key) {
    dynamic value = _data;
    for (final part in key.split('.')) {
      if (value is Map<String, dynamic> && value.containsKey(part)) {
        value = value[part];
      } else {
        return const [];
      }
    }
    return value is List ? value.whereType<String>().toList() : const [];
  }

  /// Une félicitation au hasard (« Super ! », « Génial ! »…), jamais la
  /// même que [previous].
  String praise(Random random, {String? previous}) {
    final all = list('praise');
    if (all.isEmpty) return get('bravo');
    final choices = all.length > 1
        ? all.where((p) => p != previous).toList()
        : all;
    return choices[random.nextInt(choices.length)];
  }

  static Future<GameStrings> load(String language) async {
    final lang = language == 'ar' ? 'ar' : 'fr';
    final json = await rootBundle.loadString(
      'assets/translations/$lang/games.json',
    );
    return GameStrings(lang, jsonDecode(json) as Map<String, dynamic>);
  }
}

final gameStringsProvider = FutureProvider.family<GameStrings, String>(
  (ref, language) => GameStrings.load(language),
);
