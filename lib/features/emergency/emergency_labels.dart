import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Les textes de la fiche d'urgence en français ET en arabe, en même
/// temps : un adulte qui ne connaît pas l'enfant doit pouvoir la lire,
/// quelle que soit la langue de l'app. Lus dans
/// `assets/translations/{fr,ar}/emergency.json` (section `card`).
class BilingualLabels {
  const BilingualLabels(this._fr, this._ar);

  final Map<String, dynamic> _fr;
  final Map<String, dynamic> _ar;

  String fr(String key) => _fr[key] as String? ?? key;
  String ar(String key) => _ar[key] as String? ?? key;

  /// « Allergies / الحساسية ».
  String both(String key) => '${fr(key)} / ${ar(key)}';

  static Future<BilingualLabels> load([AssetBundle? bundle]) async {
    final assets = bundle ?? rootBundle;
    Future<Map<String, dynamic>> read(String language) async {
      final text = await assets.loadString(
        'assets/translations/$language/emergency.json',
      );
      final json = jsonDecode(text) as Map<String, dynamic>;
      return json['card'] as Map<String, dynamic>? ?? const {};
    }

    return BilingualLabels(await read('fr'), await read('ar'));
  }
}

final bilingualLabelsProvider = FutureProvider<BilingualLabels>(
  (ref) => BilingualLabels.load(),
);
