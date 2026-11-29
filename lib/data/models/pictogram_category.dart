import '../sentence_words.dart';
import 'pictogram.dart';

/// Une catégorie créée par le parent, dans
/// `parents/{parentId}/children/{childId}/categories/{id}`.
///
/// Elle contient au moins [minPictograms] pictogrammes : ceux choisis à sa
/// création ([pictogramIds], qui gardent aussi leur catégorie d'origine) et
/// ceux ajoutés ensuite avec cette catégorie.
class PictogramCategory {
  const PictogramCategory({
    required this.id,
    required this.labelFr,
    required this.labelAr,
    required this.pictogramIds,
    required this.createdAt,
  });

  static const int minPictograms = 4;

  /// Vide pour une catégorie pas encore enregistrée.
  final String id;
  final String labelFr;
  final String labelAr;
  final List<String> pictogramIds;
  final DateTime createdAt;

  String label(String language) => language == 'ar' ? labelAr : labelFr;

  bool get isValid =>
      labelFr.trim().isNotEmpty &&
      labelAr.trim().isNotEmpty &&
      pictogramIds.length >= minPictograms;

  /// Pour Firestore et pour le cache Hive (date en millisecondes).
  Map<String, dynamic> toMap() => {
    'labelFr': labelFr,
    'labelAr': labelAr,
    'pictogrammes': pictogramIds,
    'creeLe': createdAt.millisecondsSinceEpoch,
  };

  factory PictogramCategory.fromMap(String id, Map<dynamic, dynamic> map) {
    final created = map['creeLe'];
    return PictogramCategory(
      id: id,
      labelFr: map['labelFr'] as String? ?? '',
      labelAr: map['labelAr'] as String? ?? '',
      pictogramIds: [
        for (final p in map['pictogrammes'] as List? ?? const []) '$p',
      ],
      createdAt: created is num
          ? DateTime.fromMillisecondsSinceEpoch(created.toInt())
          : DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Les catégories et leurs pictogrammes, dans l'ordre d'affichage : celles
/// de l'app, puis celles du parent. Une catégorie vide n'apparaît pas.
///
/// [grammar] : montrer aussi les mots de l'app qui ne servent qu'à
/// construire des phrases (pronoms, conjugaisons, petits mots).
Map<String, List<Pictogram>> groupByCategory(
  List<Pictogram> all,
  List<PictogramCategory> custom, {
  List<String> first = const [],
  bool grammar = false,
}) {
  const grammarOnly = {
    sentenceCategoryWords,
    sentenceCategoryActions,
    sentenceCategoryLinks,
  };
  final appWords = {
    for (final w in sentenceWords)
      if (!w.id.startsWith(infinitivePrefix)) w.id,
  };
  final groups = <String, List<Pictogram>>{
    for (final c in [...first, ...addableCategories]) c: [],
    for (final c in custom) c.id: [],
  };
  for (final p in all) {
    if (!grammar &&
        appWords.contains(p.id) &&
        grammarOnly.contains(p.category)) {
      continue;
    }
    groups.putIfAbsent(p.category, () => []).add(p);
  }
  for (final c in custom) {
    final list = groups[c.id]!;
    final ids = {for (final p in list) p.id};
    list.addAll(
      all.where((p) => c.pictogramIds.contains(p.id) && !ids.contains(p.id)),
    );
  }
  groups.removeWhere((category, list) => list.isEmpty);
  return groups;
}
