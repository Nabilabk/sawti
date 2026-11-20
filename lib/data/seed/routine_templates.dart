import '../models/pictogram.dart';
import '../models/routine.dart';
import 'base_pictograms.dart';

/// Un modèle de routine prêt à l'emploi. Son nom est traduit au moment de
/// l'ajout (clé `space.templates.{id}`), puis le parent peut le modifier.
class RoutineTemplate {
  const RoutineTemplate({
    required this.id,
    required this.moment,
    required this.steps,
  });

  final String id;

  /// `matin`, `apres-midi` ou `soir`.
  final String moment;

  /// Étapes : des pictogrammes de base ([basePictograms]).
  final List<RoutineStep> steps;

  /// La routine à enregistrer, avec le nom [name] (déjà traduit).
  Routine toRoutine(String name) =>
      Routine(id: '', name: name, moment: moment, steps: steps);

  /// Les pictogrammes de base dont le modèle a besoin et que l'enfant n'a
  /// pas encore ([childPictogramIds]) : ils sont ajoutés avec la routine.
  List<Pictogram> missingPictograms(Set<String> childPictogramIds) {
    final byId = {for (final p in basePictograms) p.id: p};
    return [
      for (final id in {for (final step in steps) step.pictogramId})
        if (!childPictogramIds.contains(id) && byId[id] != null) byId[id]!,
    ];
  }
}

/// Les 4 modèles : matin, soir, école et bain.
const List<RoutineTemplate> routineTemplates = [
  RoutineTemplate(
    id: 'matin',
    moment: 'matin',
    steps: [
      RoutineStep(pictogramId: 'reveil', durationMinutes: 5),
      RoutineStep(pictogramId: 'toilettes', durationMinutes: 5),
      RoutineStep(pictogramId: 'se_laver_visage', durationMinutes: 5),
      RoutineStep(pictogramId: 's_habiller', durationMinutes: 10),
      RoutineStep(pictogramId: 'petit_dejeuner', durationMinutes: 15),
      RoutineStep(pictogramId: 'se_brosser_les_dents', durationMinutes: 5),
    ],
  ),
  RoutineTemplate(
    id: 'soir',
    moment: 'soir',
    steps: [
      RoutineStep(pictogramId: 'manger', durationMinutes: 20),
      RoutineStep(pictogramId: 'jouer', durationMinutes: 15),
      RoutineStep(pictogramId: 'pyjama', durationMinutes: 5),
      RoutineStep(pictogramId: 'se_brosser_les_dents', durationMinutes: 5),
      RoutineStep(pictogramId: 'aller_dormir', durationMinutes: 5),
    ],
  ),
  RoutineTemplate(
    id: 'ecole',
    moment: 'matin',
    steps: [
      RoutineStep(pictogramId: 's_habiller', durationMinutes: 10),
      RoutineStep(pictogramId: 'chaussures', durationMinutes: 5),
      RoutineStep(pictogramId: 'cartable', durationMinutes: 5),
      RoutineStep(pictogramId: 'aller_ecole', durationMinutes: 15),
    ],
  ),
  RoutineTemplate(
    id: 'bain',
    moment: 'soir',
    steps: [
      RoutineStep(pictogramId: 'toilettes', durationMinutes: 5),
      RoutineStep(pictogramId: 'bain', durationMinutes: 15),
      RoutineStep(pictogramId: 'pyjama', durationMinutes: 5),
      RoutineStep(pictogramId: 'se_brosser_les_dents', durationMinutes: 5),
    ],
  ),
];
