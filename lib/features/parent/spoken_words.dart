/// Transforme ce que le parent a dit (« pomme, banane et du lait ») en mots
/// à chercher dans la banque d'images. La reconnaissance vocale ne met
/// presque jamais de virgules : les mots sont alors séparés un par un, en
/// gardant ensemble « pomme de terre » ou « brosse à dents ».
library;

/// Mots ajoutés en une seule fois, au plus.
const int maxSpokenWords = 10;

/// Petits mots français enlevés devant un mot, et qui séparent deux mots.
const Set<String> _separators = {
  'le',
  'la',
  'les',
  'un',
  'une',
  'du',
  'des',
  'et',
  'puis',
  'avec',
  'ensuite',
  'aussi',
  'mon',
  'ma',
  'mes',
};

/// Petits mots qui relient deux mots (« pomme de terre »).
const Set<String> _connectors = {'de', 'à', 'a', 'au', 'aux', 'en'};

/// Mots arabes qui commencent par « و » sans que ce soit « et ».
const Set<String> _startsWithWaw = {
  'ورد',
  'وردة',
  'ورق',
  'ورقة',
  'وسادة',
  'ولد',
  'وجه',
  'واحد',
  'وقت',
  'وزة',
  'وعاء',
  'وشاح',
};

/// Les mots de [heard], sans doublon, [maxSpokenWords] au plus. Avec
/// [several] à `false`, tout ce qui est dit est **un** mot.
List<String> splitSpokenWords(
  String heard, {
  required String language,
  bool several = true,
}) {
  final text = heard
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll(RegExp(r'[.!?؟;؛]'), ',')
      .trim();
  final arabic = language == 'ar';
  if (!several) {
    final word = _clean(text.replaceAll(RegExp('[,،]'), ' '), arabic: arabic);
    return word.isEmpty ? const [] : [word];
  }

  final List<String> words;
  if (RegExp('[,،\n]').hasMatch(text)) {
    words = [
      for (final part in text.split(RegExp('[,،\n]')))
        ...arabic ? [part] : part.split(RegExp(r'\s+et\s+')),
    ];
  } else {
    words = arabic ? _splitArabic(text) : _splitFrench(text);
  }
  final result = <String>{};
  for (final word in words) {
    final clean = _clean(word, arabic: arabic);
    if (clean.isNotEmpty) result.add(clean);
  }
  return result.take(maxSpokenWords).toList();
}

List<String> _splitFrench(String text) {
  final tokens = _tokens(text);
  final words = <String>[];
  var join = false;
  for (var i = 0; i < tokens.length; i++) {
    final token = tokens[i];
    final next = i + 1 < tokens.length ? tokens[i + 1] : null;
    if (_connectors.contains(token) && next != null) {
      // « de la confiture », « de l'eau » : un nouveau mot, pas un lien.
      final partitive =
          token == 'de' && (next == 'la' || next.startsWith("l'"));
      if (words.isNotEmpty && !partitive && !_separators.contains(next)) {
        words.last = '${words.last} $token';
        join = true;
      }
      continue;
    }
    if (_separators.contains(token) || _connectors.contains(token)) continue;
    if (words.isNotEmpty && (join || token.startsWith("d'"))) {
      words.last = '${words.last} $token';
    } else {
      words.add(token);
    }
    join = false;
  }
  return words;
}

List<String> _splitArabic(String text) => [
  for (final (index, token) in _tokens(text).indexed)
    // « وموز » : « et banane ».
    index > 0 &&
            token.startsWith('و') &&
            token.length >= 4 &&
            !_startsWithWaw.contains(token)
        ? token.substring(1)
        : token,
];

List<String> _tokens(String text) => [
  for (final token in text.split(RegExp(r'\s+')))
    if (token.isNotEmpty) token,
];

/// Enlève l'article devant un mot (« la pomme », « l'eau », « الحليب »).
String _clean(String word, {required bool arabic}) {
  final tokens = _tokens(word);
  if (arabic) {
    if (tokens.length == 1 &&
        tokens.first.startsWith('ال') &&
        tokens.first.length >= 5) {
      return tokens.first.substring(2);
    }
    return tokens.join(' ');
  }
  while (tokens.length > 1 && _separators.contains(tokens.first)) {
    tokens.removeAt(0);
  }
  // « de la confiture », « de l'eau ».
  if (tokens.length > 1 && tokens.first == 'de') {
    tokens.removeAt(0);
    if (tokens.length > 1 && tokens.first == 'la') tokens.removeAt(0);
  }
  if (tokens.isEmpty) return '';
  if (RegExp("^[ld]'.").hasMatch(tokens.first)) {
    tokens.first = tokens.first.substring(2);
  }
  return tokens.join(' ');
}
