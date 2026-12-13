import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/scanning.dart';
import '../../data/models/pictogram.dart';
import '../../data/sentence_words.dart';
import '../communication/sentence_state.dart';
import '../counting/train_widgets.dart';
import 'pictogram_picker.dart';
import 'train_page.dart';

/// Une grille d'images à choisir (récompenses, « Je choisis ») : le choix
/// grossit, les autres s'effacent.
class ChoiceGrid extends StatelessWidget {
  const ChoiceGrid({
    super.key,
    required this.options,
    required this.label,
    required this.onChoose,
    required this.animation,
    this.chosenId,
    this.bottomPadding = 96,
  });

  final List<Pictogram> options;
  final String Function(Pictogram p) label;
  final ValueChanged<Pictogram> onChoose;
  final Duration animation;
  final String? chosenId;

  /// Place du nuage du coin calme, en bas.
  final double bottomPadding;

  static const _tints = [
    Color(0xFFFFF1C9),
    Color(0xFFDDF3DD),
    Color(0xFFDCEBFA),
    Color(0xFFFBE1EA),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > constraints.maxHeight;
        final count = options.length;
        final columns = wide ? count.clamp(1, 4) : (count <= 2 ? 1 : 2);
        final rows = (count / columns).ceil();
        const gap = 16.0;
        // Toutes les images tiennent à l'écran, sans défiler si possible.
        final height =
            ((constraints.maxHeight - 16 - bottomPadding - gap * (rows - 1)) /
                    rows)
                .clamp(130.0, 420.0);
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPadding),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
            mainAxisExtent: height,
          ),
          itemCount: count,
          itemBuilder: (context, index) {
            final option = options[index];
            final chosen = chosenId;
            return AnimatedOpacity(
              duration: animation,
              opacity: chosen == null || chosen == option.id ? 1 : 0.25,
              child: AnimatedScale(
                duration: animation,
                curve: Curves.easeOutBack,
                scale: chosen == option.id ? 1.05 : 1,
                child: ScanTarget(
                  onSelect: chosen == null ? () => onChoose(option) : null,
                  radius: 26,
                  child: _ChoiceCard(
                    key: ValueKey('choix_${option.id}'),
                    pictogram: option,
                    label: label(option),
                    tint: _tints[index % _tints.length],
                    onTap: () => onChoose(option),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.pictogram,
    required this.label,
    required this.tint,
    required this.onTap,
  });

  final Pictogram pictogram;
  final String label;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Container(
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
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: tint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: PictogramImage(pictogram.image),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: TrainColors.ink,
                          ),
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

/// Une image choisie, montrée en grand (à l'enfant et à l'adulte).
class BigChoice extends StatelessWidget {
  const BigChoice({
    super.key,
    required this.pictogram,
    required this.label,
    this.onAgain,
    this.againLabel,
  });

  final Pictogram pictogram;
  final String label;
  final VoidCallback? onAgain;
  final String? againLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: TrainColors.violet, width: 6),
              ),
              child: PictogramImage(pictogram.image),
            ),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: Theme.of(context).textTheme.displaySmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (onAgain != null) ...[
            const SizedBox(height: 12),
            TrainButton(
              label: againLabel ?? 'boards.choose_again'.tr(),
              icon: Icons.replay_rounded,
              filled: false,
              onPressed: onAgain,
            ),
          ],
        ],
      ),
    );
  }
}

/// « Ensuite » : le rappel des récompenses, pendant la routine.
class RewardStrip extends StatelessWidget {
  const RewardStrip({super.key, required this.rewards, required this.label});

  final List<Pictogram> rewards;
  final String Function(Pictogram p) label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: trainCard(color: TrainColors.cream, radius: 22),
      child: Row(
        children: [
          const Icon(Icons.card_giftcard_rounded, color: TrainColors.amber),
          const SizedBox(width: 8),
          Text(
            'boards.then'.tr(),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: TrainColors.ink,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final p in rewards)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 10),
                      child: Semantics(
                        label: label(p),
                        image: true,
                        child: SizedBox.square(
                          dimension: 52,
                          child: PictogramImage(p.image),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Côté parent : une petite liste d'images choisies, avec « Ajouter ».
class PictogramChips extends ConsumerWidget {
  const PictogramChips({
    super.key,
    required this.ids,
    required this.max,
    required this.onChanged,
    this.addLabel,
    this.pleasantFirst = false,
  });

  final List<String> ids;
  final int max;
  final ValueChanged<List<String>> onChanged;
  final String? addLabel;

  /// Montre d'abord les activités et les aliments (récompenses).
  final bool pleasantFirst;

  Future<void> _add(BuildContext context) async {
    final picked = await showPictogramPicker(
      context,
      first: pleasantFirst
          ? const [sentenceCategoryActivities, sentenceCategoryFood]
          : const ['routine'],
    );
    if (picked == null || ids.contains(picked.id)) return;
    onChanged([...ids, picked.id]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byId = {for (final p in ref.watch(allPictogramsProvider)) p.id: p};
    final arabic = context.locale.languageCode == 'ar';
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final id in ids)
          if (byId[id] case final p?)
            InputChip(
              avatar: SizedBox.square(
                dimension: 32,
                child: PictogramImage(p.image),
              ),
              label: Text(arabic ? p.labelAr : p.labelFr),
              onDeleted: () => onChanged([
                for (final other in ids)
                  if (other != id) other,
              ]),
            ),
        if (ids.length < max)
          ActionChip(
            avatar: const Icon(Icons.add),
            label: Text(addLabel ?? 'boards.parent.add_option'.tr()),
            onPressed: () => _add(context),
          ),
      ],
    );
  }
}
