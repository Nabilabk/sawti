import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/pictogram_image.dart';
import '../../../core/widgets/pop_on_tap.dart';
import '../../boards/train_page.dart';
import '../../counting/train_widgets.dart';
import '../game_type.dart';
import '../games_menu_screen.dart';
import 'sequence_cover.dart';
import 'sequence_game.dart';

/// Avant une partie : les activités de tous les jours, ou l'une des
/// routines de l'enfant (« Remets ta routine du matin dans l'ordre »).
class SequencePicker extends StatelessWidget {
  const SequencePicker({
    super.key,
    required this.routines,
    required this.onPick,
    required this.onBack,
  });

  final List<RoutineSequence> routines;

  /// `null` : les activités de tous les jours.
  final ValueChanged<RoutineSequence?> onPick;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return TrainPage(
      title: GameType.sequence.titleKey.tr(),
      bubble: 'games.sequence.choose'.tr(),
      bubbleHint: 'games.sequence.choose_hint'.tr(),
      onBack: onBack,
      child: GridView.extent(
        // Tout en bas : la place du nuage du coin calme.
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        maxCrossAxisExtent: 260,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.9,
        children: [
          for (final (i, routine) in [null, ...routines].indexed)
            _PickerCard(
              label: routine?.name ?? 'games.sequence.everyday'.tr(),
              tint: gameTints[i % gameTints.length].$1,
              onTap: () => onPick(routine),
              picture: routine == null
                  ? const SequenceCover()
                  : Row(
                      children: [
                        for (final step in routine.steps.take(3))
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: PictogramImage(step.image),
                            ),
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

class _PickerCard extends StatelessWidget {
  const _PickerCard({
    required this.label,
    required this.tint,
    required this.picture,
    required this.onTap,
  });

  final String label;
  final Color tint;
  final Widget picture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PopOnTap(
      scale: 1.03,
      child: DecoratedBox(
        decoration: trainCard(),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(26),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(child: picture),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: TrainColors.ink,
                      fontWeight: FontWeight.w800,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
