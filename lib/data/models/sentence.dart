import '../sentence_grammar.dart';
import 'pictogram.dart';

/// Nombre maximum de pictogrammes dans une phrase, sans compter les mots de
/// liaison (dans, et, pour…).
const int maxSentenceLength = 7;

/// Une phrase construite par l'enfant (ou préparée par le parent), gardée
/// dans `parents/{parentId}/children/{childId}/sentences/{id}`.
///
/// L'id est fait des ids des pictogrammes : la même phrase refaite garde le
/// même document, et son [useCount] augmente.
class Sentence {
  const Sentence({
    required this.pictogramIds,
    required this.texteFr,
    required this.texteAr,
    this.useCount = 0,
    this.favorite = false,
    this.fromParent = false,
    this.lastUsed,
  });

  /// Les pictogrammes, dans l'ordre de la phrase.
  final List<String> pictogramIds;
  final String texteFr;
  final String texteAr;

  /// Nombre de fois où la phrase a été lue.
  final int useCount;

  /// Gardée dans l'onglet « Favoris » de l'enfant.
  final bool favorite;

  /// Préparée par le parent (« J'ai besoin d'aide »).
  final bool fromParent;
  final DateTime? lastUsed;

  String get id => idFor(pictogramIds);

  String text(String language) => language == 'ar' ? texteAr : texteFr;

  /// L'id du document d'une phrase faite de [pictogramIds].
  static String idFor(List<String> pictogramIds) =>
      'p_${pictogramIds.join('~')}';

  /// Une phrase faite des [pictograms] (textes construits automatiquement).
  factory Sentence.of(
    List<Pictogram> pictograms, {
    int useCount = 0,
    bool favorite = false,
    bool fromParent = false,
    DateTime? lastUsed,
  }) {
    return Sentence(
      pictogramIds: [for (final p in pictograms) p.id],
      texteFr: sentenceText(pictograms, 'fr'),
      texteAr: sentenceText(pictograms, 'ar'),
      useCount: useCount,
      favorite: favorite,
      fromParent: fromParent,
      lastUsed: lastUsed,
    );
  }

  Sentence copyWith({
    int? useCount,
    bool? favorite,
    bool? fromParent,
    DateTime? lastUsed,
  }) {
    return Sentence(
      pictogramIds: pictogramIds,
      texteFr: texteFr,
      texteAr: texteAr,
      useCount: useCount ?? this.useCount,
      favorite: favorite ?? this.favorite,
      fromParent: fromParent ?? this.fromParent,
      lastUsed: lastUsed ?? this.lastUsed,
    );
  }

  /// Les pictogrammes de la phrase trouvés dans [available] (un
  /// pictogramme retiré du tableau est simplement sauté).
  List<Pictogram> resolve(List<Pictogram> available) {
    final byId = {for (final p in available) p.id: p};
    return [
      for (final id in pictogramIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  /// Pour Firestore et pour le cache Hive (dates en millisecondes).
  Map<String, dynamic> toMap() {
    return {
      'pictogrammes': pictogramIds,
      'texteFr': texteFr,
      'texteAr': texteAr,
      'utilisations': useCount,
      'favori': favorite,
      'parent': fromParent,
      if (lastUsed != null) 'derniere': lastUsed!.millisecondsSinceEpoch,
    };
  }

  factory Sentence.fromMap(Map<dynamic, dynamic> map) {
    final last = map['derniere'];
    return Sentence(
      pictogramIds: [
        for (final id in map['pictogrammes'] as List? ?? const []) '$id',
      ],
      texteFr: map['texteFr'] as String? ?? '',
      texteAr: map['texteAr'] as String? ?? '',
      useCount: (map['utilisations'] as num?)?.toInt() ?? 0,
      favorite: map['favori'] as bool? ?? false,
      fromParent: map['parent'] as bool? ?? false,
      lastUsed: last is num
          ? DateTime.fromMillisecondsSinceEpoch(last.toInt())
          : null,
    );
  }
}

/// Les [count] pictogrammes qui suivent le plus souvent [lastId] dans les
/// phrases déjà faites (pondérés par leur nombre d'utilisations). Sans
/// [lastId] : les premiers mots les plus fréquents.
List<String> suggestNext(
  List<Sentence> sentences,
  String? lastId, {
  int count = 3,
  Set<String> exclude = const {},
}) {
  final scores = <String, int>{};
  for (final sentence in sentences) {
    final ids = sentence.pictogramIds;
    final weight = sentence.useCount < 1 ? 1 : sentence.useCount;
    if (lastId == null) {
      if (ids.isNotEmpty) scores[ids.first] = (scores[ids.first] ?? 0) + weight;
      continue;
    }
    for (var i = 0; i < ids.length - 1; i++) {
      if (ids[i] == lastId) {
        scores[ids[i + 1]] = (scores[ids[i + 1]] ?? 0) + weight;
      }
    }
  }
  final ranked = scores.entries.where((e) => !exclude.contains(e.key)).toList()
    ..sort((a, b) {
      final byScore = b.value.compareTo(a.value);
      return byScore != 0 ? byScore : a.key.compareTo(b.key);
    });
  return [for (final e in ranked.take(count)) e.key];
}
