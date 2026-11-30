import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/constants/limits.dart';

/// Un résultat de recherche dans la banque ARASAAC.
class ArasaacResult {
  const ArasaacResult({required this.id, required this.keyword});

  final int id;

  /// Le mot trouvé, dans la langue de la recherche.
  final String keyword;

  /// Image PNG de 500 px, affichable par PictogramImage (adresse https).
  String get imageUrl =>
      'https://static.arasaac.org/pictograms/$id/${id}_500.png';
}

/// Pas d'Internet ou serveur injoignable.
class ArasaacOfflineException implements Exception {
  const ArasaacOfflineException();
}

/// Le serveur a répondu par une erreur.
class ArasaacServerException implements Exception {
  const ArasaacServerException(this.statusCode);
  final int statusCode;
}

/// Recherche dans la banque ARASAAC (auteur : Sergio Palao,
/// licence CC BY-NC-SA, attribution à afficher dans « À propos »).
class ArasaacService {
  ArasaacService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _host = 'api.arasaac.org';
  static const _timeout = Timeouts.request;

  /// Cherche [word] en [language] (`fr` ou `ar`). Liste vide si rien.
  Future<List<ArasaacResult>> search(String word, String language) async {
    final query = word.trim();
    if (query.isEmpty) return const [];

    final uri = Uri.https(_host, '/v1/pictograms/$language/search/$query');

    final http.Response response;
    try {
      response = await _client.get(uri).timeout(_timeout);
    } on SocketException {
      throw const ArasaacOfflineException();
    } on TimeoutException {
      throw const ArasaacOfflineException();
    } on http.ClientException {
      throw const ArasaacOfflineException();
    }

    // 404 : ARASAAC répond ainsi quand aucun pictogramme ne correspond.
    if (response.statusCode == 404) return const [];
    if (response.statusCode != 200) {
      throw ArasaacServerException(response.statusCode);
    }

    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! List) return const [];

    final results = <ArasaacResult>[];
    for (final item in data) {
      if (item is! Map<String, dynamic>) continue;
      final id = item['_id'];
      if (id is! int) continue;
      results.add(ArasaacResult(id: id, keyword: _bestKeyword(item, query)));
    }
    return results.take(60).toList();
  }

  /// Le mot d'un pictogramme dans [language], pour préremplir l'autre
  /// langue. Renvoie `null` si introuvable ou hors ligne.
  Future<String?> labelIn(int id, String language) async {
    try {
      final uri = Uri.https(_host, '/v1/pictograms/$language/$id');
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode != 200) return null;
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map<String, dynamic>) return null;
      final keyword = _firstKeyword(data, '');
      return keyword.isEmpty ? null : keyword;
    } catch (_) {
      return null;
    }
  }

  static String _firstKeyword(Map<String, dynamic> item, String fallback) {
    final keywords = item['keywords'];
    if (keywords is List && keywords.isNotEmpty) {
      final first = keywords.first;
      if (first is Map<String, dynamic>) {
        final keyword = first['keyword'];
        if (keyword is String && keyword.isNotEmpty) return keyword;
      }
    }
    return fallback;
  }

  /// Le mot qui contient la recherche, sinon le premier mot du pictogramme.
  static String _bestKeyword(Map<String, dynamic> item, String query) {
    final keywords = item['keywords'];
    if (keywords is List) {
      final q = query.toLowerCase();
      for (final entry in keywords) {
        if (entry is Map<String, dynamic>) {
          final keyword = entry['keyword'];
          if (keyword is String && keyword.toLowerCase().contains(q)) {
            return keyword;
          }
        }
      }
    }
    return _firstKeyword(item, query);
  }
}

final arasaacServiceProvider = Provider<ArasaacService>((ref) {
  return ArasaacService();
});
