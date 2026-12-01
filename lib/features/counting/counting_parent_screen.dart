import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/child.dart';
import '../../data/models/counting_profile.dart';
import '../../data/models/letters_profile.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import 'counting.dart';

/// Côté parent : les objets que l'enfant compte (pommes, étoiles,
/// ballons ou l'un de ses pictogrammes), l'écriture des chiffres en arabe,
/// et les nombres maîtrisés ou à retravailler.
class CountingParentScreen extends ConsumerWidget {
  const CountingParentScreen({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref,
    Child child, {
    String? objects,
    bool? easternDigits,
  }) async {
    final repository = ref.read(childRepositoryProvider);
    if (repository == null) return;
    try {
      await repository.saveCountingSettings(
        child.id,
        objects: objects ?? child.counting.objects,
        easternDigits: easternDigits ?? child.counting.easternDigits,
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('games.counting.parent.saveError'.tr())),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'games.counting.parent.title'.tr(args: [child?.firstName ?? '']),
        ),
      ),
      body: SafeArea(
        child: child == null
            ? Center(child: Text('progress.noChild'.tr()))
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SectionHeader(title: 'games.counting.parent.objects'.tr()),
                  const SizedBox(height: 4),
                  Text(
                    'games.counting.parent.objectsHint'.tr(),
                    style: ParentTheme.body(14, color: ParentColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                  _ObjectsPicker(
                    selected: child.counting.objects,
                    onPick: (objects) =>
                        _save(context, ref, child, objects: objects),
                  ),
                  const SizedBox(height: 24),
                  SectionHeader(title: 'games.counting.parent.digits'.tr()),
                  const SizedBox(height: 8),
                  ParentCard(
                    padding: EdgeInsets.zero,
                    child: SwitchListTile(
                      value: child.counting.easternDigits,
                      onChanged: (value) =>
                          _save(context, ref, child, easternDigits: value),
                      title: Text('games.counting.parent.easternDigits'.tr()),
                      subtitle: Text(
                        'games.counting.parent.easternDigitsHint'.tr(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SectionHeader(title: 'games.counting.parent.progress'.tr()),
                  const SizedBox(height: 8),
                  CountingProgressCard(profile: child.counting),
                ],
              ),
      ),
    );
  }
}

/// Le choix des objets : les 3 dessins, puis les pictogrammes de l'enfant.
class _ObjectsPicker extends ConsumerWidget {
  const _ObjectsPicker({required this.selected, required this.onPick});

  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pictograms = ref.watch(pictogramsProvider).value ?? const [];
    final language = context.locale.languageCode;

    Widget tile({
      required String id,
      required String label,
      required Widget image,
    }) {
      final isSelected = id == selected;
      return Semantics(
        selected: isSelected,
        button: true,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(ParentTheme.radius),
          onTap: () => onPick(id),
          child: Container(
            width: 92,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: ParentColors.surface,
              borderRadius: BorderRadius.circular(ParentTheme.radius),
              border: Border.all(
                color: isSelected ? ParentColors.accent : ParentColors.border,
                width: isSelected ? 3 : 1,
              ),
            ),
            child: Column(
              children: [
                SizedBox.square(dimension: 52, child: image),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(13, weight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final kind in CountingProfile.drawnObjects)
          tile(
            id: kind,
            label: 'games.counting.objects.$kind'.tr(),
            image: CountObjectView(item: CountItem.drawn(kind), size: 52),
          ),
        for (final p in pictograms)
          tile(
            id: p.id,
            label: language == 'ar' ? p.labelAr : p.labelFr,
            image: PictogramImage(p.image),
          ),
      ],
    );
  }
}

/// Les nombres maîtrisés (trouvés du premier coup 3 fois de suite), en
/// cours, et à retravailler. Aussi dans les statistiques.
class CountingProgressCard extends StatelessWidget {
  const CountingProgressCard({super.key, required this.profile});

  final CountingProfile profile;

  @override
  Widget build(BuildContext context) {
    List<String> text(List<int> numbers) => [for (final n in numbers) '$n'];
    return StreakProgressCard(
      keys: 'games.counting.parent',
      mastered: text(profile.mastered),
      learning: text(profile.learning),
      toRework: text(profile.toRework),
    );
  }
}

/// Les lettres maîtrisées, en cours et à retravailler (statistiques).
class LettersProgressCard extends StatelessWidget {
  const LettersProgressCard({super.key, required this.profile});

  final LettersProfile profile;

  @override
  Widget build(BuildContext context) {
    return StreakProgressCard(
      keys: 'games.letters.parent',
      mastered: profile.mastered,
      learning: profile.learning,
      toRework: profile.toRework,
    );
  }
}

/// Trois listes (maîtrisés, en cours, à retravailler) avec les textes de
/// [keys] (`games.counting.parent` ou `games.letters.parent`).
class StreakProgressCard extends StatelessWidget {
  const StreakProgressCard({
    super.key,
    required this.keys,
    required this.mastered,
    required this.learning,
    required this.toRework,
  });

  final String keys;
  final List<String> mastered;
  final List<String> learning;
  final List<String> toRework;

  @override
  Widget build(BuildContext context) {
    if (mastered.isEmpty && learning.isEmpty && toRework.isEmpty) {
      return ParentCard(
        child: Text(
          '$keys.noProgress'.tr(),
          style: ParentTheme.body(14, color: ParentColors.textMuted),
        ),
      );
    }
    Widget line(String key, List<String> items, Color fg, Color bg) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            key.tr(args: ['${items.length}']),
            style: ParentTheme.body(14, weight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          if (items.isEmpty)
            Text(
              '—',
              style: ParentTheme.body(14, color: ParentColors.textMuted),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final item in items)
                  Container(
                    constraints: const BoxConstraints(minWidth: 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      item,
                      textAlign: TextAlign.center,
                      style: ParentTheme.body(
                        15,
                        weight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );

    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          line(
            '$keys.mastered',
            mastered,
            ParentColors.green,
            ParentColors.greenSoft,
          ),
          line(
            '$keys.learning',
            learning,
            ParentColors.ink,
            ParentColors.accentSoft,
          ),
          line(
            '$keys.toRework',
            toRework,
            ParentColors.amber,
            ParentColors.amberSoft,
          ),
          Text(
            '$keys.reworkHint'.tr(),
            style: ParentTheme.body(13, color: ParentColors.textMuted),
          ),
        ],
      ),
    );
  }
}
