import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/widgets/offline_banner.dart';
import '../../core/widgets/child_avatar.dart';
import '../../data/models/child.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import '../goals/goals_screen.dart';
import '../notes/notes_screen.dart';
import '../progress/advanced_stats_screen.dart';
import '../progress/progress_screen.dart';

/// Fiche d'un enfant pour le thérapeute : lecture seule. Il voit ses
/// progrès et ses routines, mais ne peut rien modifier ni supprimer.
class TherapistChildScreen extends ConsumerWidget {
  const TherapistChildScreen({super.key, required this.child});

  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ChildKey key = (parentId: child.parentId, childId: child.id);
    final routines = ref.watch(childRoutinesProvider(key));
    final pictograms = ref.watch(childPictogramsProvider(key)).value ?? [];
    final byId = {for (final p in pictograms) p.id: p};
    final arabic = context.locale.languageCode == 'ar';
    final textTheme = Theme.of(context).textTheme;
    final unread = ref.watch(unreadNotesCountProvider(key));

    return Scaffold(
      appBar: AppBar(title: Text(child.firstName)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                ChildAvatar(
                  firstName: child.firstName,
                  photo: child.photo,
                  avatar: child.avatar,
                  radius: 32,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(child.firstName, style: textTheme.titleLarge),
                      Text('therapist.childAge'.tr(args: ['${child.age}'])),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('therapist.readOnly'.tr(), style: textTheme.bodySmall),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => openNotes(context, key, child.firstName),
              icon: Badge(
                isLabelVisible: unread > 0,
                label: Text('$unread'),
                child: const Icon(Icons.forum_outlined),
              ),
              label: Text('notes.open'.tr()),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: () => openGoals(context, key, child.firstName),
              icon: const Icon(Icons.flag_outlined),
              label: Text('goals.open'.tr()),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: () => openAdvancedStats(context, key, child.firstName),
              icon: const Icon(Icons.show_chart),
              label: Text('stats.open'.tr()),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ParentSpace(
                    child: ProgressScreen(
                      childKey: key,
                      childName: child.firstName,
                    ),
                  ),
                ),
              ),
              icon: const Icon(Icons.insights),
              label: Text('parent.childProgress'.tr(args: [child.firstName])),
            ),
            const SizedBox(height: 24),
            Text('therapist.routines'.tr(), style: textTheme.titleMedium),
            const SizedBox(height: 8),
            ...routines.when(
              loading: () => const [Center(child: CircularProgressIndicator())],
              error: (_, _) => [Text('parent.loadRoutinesError'.tr())],
              data: (list) => list.isEmpty
                  ? [Text('therapist.noRoutines'.tr())]
                  : [
                      for (final routine in list)
                        _RoutineCard(
                          routine: routine,
                          pictogramsById: byId,
                          arabic: arabic,
                        ),
                    ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const _RoutineCard({
    required this.routine,
    required this.pictogramsById,
    required this.arabic,
  });

  final Routine routine;
  final Map<String, Pictogram> pictogramsById;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${routine.name} · ${routine.totalMinutes} ${'parent.minutes'.tr()}',
              style: textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: routine.steps.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final step = routine.steps[index];
                  final pictogram = pictogramsById[step.pictogramId];
                  return SizedBox(
                    width: 72,
                    child: Column(
                      children: [
                        Expanded(
                          child: pictogram == null
                              ? const Icon(Icons.image_not_supported_outlined)
                              : PictogramImage(pictogram.image),
                        ),
                        Text(
                          pictogram == null
                              ? ''
                              : (arabic
                                    ? pictogram.labelAr
                                    : pictogram.labelFr),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall,
                        ),
                        Text(
                          '${step.durationMinutes} ${'parent.minutes'.tr()}',
                          style: textTheme.labelSmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
