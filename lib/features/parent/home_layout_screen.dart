import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/models/child.dart';
import '../../data/models/home_layout.dart';
import '../../data/repositories/child_repository.dart';
import '../home/home_cards.dart';


/// Écran parent « Accueil de l'enfant » : le parent choisit les cartes
/// que l'enfant voit, leur ordre (glisser-déposer) et le nombre de cartes
/// par ligne. Un aperçu montre l'accueil tel que l'enfant le verra. Chaque
/// changement est enregistré tout de suite (Firestore + Hive) et l'accueil
/// de l'enfant change aussitôt.
class HomeLayoutScreen extends ConsumerWidget {
  const HomeLayoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          child == null
              ? 'space.homeLayout.open'.tr()
              : 'space.homeLayout.title'.tr(args: [child.firstName]),
        ),
      ),
      body: child == null
          ? Center(child: Text('space.homeLayout.noChild'.tr()))
          // Une clé par enfant : changer d'enfant recharge ses réglages.
          : _LayoutEditor(key: ValueKey(child.id), child: child),
    );
  }
}

class _LayoutEditor extends ConsumerStatefulWidget {
  const _LayoutEditor({super.key, required this.child});

  final Child child;

  @override
  ConsumerState<_LayoutEditor> createState() => _LayoutEditorState();
}

class _LayoutEditorState extends ConsumerState<_LayoutEditor> {
  /// Les réglages affichés. On les change ici tout de suite, sans attendre
  /// Firestore, pour que l'écran réponde sans délai.
  late HomeLayout _layout = widget.child.homeLayout;

  Future<void> _update(HomeLayout next) async {
    setState(() => _layout = next);
    final repository = ref.read(childRepositoryProvider);
    if (repository == null) return;
    try {
      await repository.saveHomeLayout(widget.child.id, next);
    } catch (error) {
      debugPrint("Sauvegarde de l'accueil impossible : $error");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('space.homeLayout.saveError'.tr())),
      );
    }
  }

  void _reorder(int oldIndex, int newIndex) {
    // onReorderItem donne déjà la place finale de la carte.
    final order = [..._layout.order];
    final card = order.removeAt(oldIndex);
    order.insert(newIndex, card);
    _update(_layout.copyWith(order: order));
  }

  @override
  Widget build(BuildContext context) {
    final visibleCount = _layout.visible.length;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ReorderableListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          // Nos propres poignées ⋮⋮ (au début de la ligne) : le reste de la
          // ligne reste libre pour l'interrupteur.
          buildDefaultDragHandles: false,
          header: _Header(
            childName: widget.child.firstName,
            layout: _layout,
            onChanged: _update,
          ),
          itemCount: _layout.order.length,
          onReorderItem: _reorder,
          // La carte qu'on déplace se soulève un peu.
          proxyDecorator: (child, index, animation) => Material(
            color: Colors.transparent,
            elevation: 6,
            borderRadius: BorderRadius.circular(16),
            child: child,
          ),
          itemBuilder: (context, index) {
            final card = _layout.order[index];
            final shown = !_layout.hidden.contains(card);
            return Padding(
              key: ValueKey(card),
              padding: const EdgeInsets.only(bottom: 8),
              child: _CardRow(
                card: card,
                index: index,
                shown: shown,
                // La dernière carte affichée ne peut pas être masquée.
                locked: shown && visibleCount == 1,
                onToggle: (value) => _update(_layout.toggle(card, value)),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Le haut de l'écran : aperçu, préréglages, cartes par ligne, puis le
/// titre de la liste des cartes.
class _Header extends StatelessWidget {
  const _Header({
    required this.childName,
    required this.layout,
    required this.onChanged,
  });

  final String childName;
  final HomeLayout layout;
  final ValueChanged<HomeLayout> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = layout.preset;
    final muted = ParentTheme.body(13, color: ParentColors.textMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Aperçu : l'accueil tel que l'enfant le verra.
        ParentCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Overline('space.homeLayout.preview'.tr())),
                  Flexible(
                    child: ParentChip(
                      icon: Icons.visibility_outlined,
                      label: 'space.homeLayout.shown'.tr(
                        args: [
                          '${layout.visible.length}',
                          '${HomeCard.values.length}',
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'space.homeLayout.intro'.tr(args: [childName]),
                style: ParentTheme.body(14, color: ParentColors.textMuted),
              ),
              const SizedBox(height: 16),
              Center(child: _PhonePreview(layout: layout)),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Préréglages.
        SectionHeader(title: 'space.homeLayout.presets'.tr()),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, preset) in HomePreset.values.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: _PresetTile(
                  preset: preset,
                  selected: current == preset,
                  onTap: () => onChanged(layout.withPreset(preset)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),

        // Cartes par ligne.
        SectionHeader(title: 'space.homeLayout.perRow'.tr()),
        const SizedBox(height: 10),
        ParentCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('space.homeLayout.perRowHint'.tr(), style: muted),
              const SizedBox(height: 12),
              SegmentedButton<int>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: 0,
                    label: Text('space.homeLayout.auto'.tr()),
                  ),
                  for (final count in const [2, 3, 4])
                    ButtonSegment(value: count, label: Text('$count')),
                ],
                selected: {layout.perRow},
                onSelectionChanged: (selection) =>
                    onChanged(layout.copyWith(perRow: selection.first)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // Titre de la liste des cartes (la liste suit, sous le header).
        SectionHeader(title: 'space.homeLayout.list'.tr()),
        Text('space.homeLayout.listHint'.tr(), style: muted),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Un préréglage : icône, nom et nombre de cartes. Entouré quand il
/// correspond aux cartes affichées.
class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final HomePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = switch (preset) {
      HomePreset.beginner => Icons.filter_3_rounded,
      HomePreset.intermediate => Icons.filter_6_rounded,
      HomePreset.complete => Icons.apps_rounded,
    };
    final color = selected ? ParentColors.accent : ParentColors.textMuted;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            decoration: BoxDecoration(
              color: selected
                  ? ParentColors.accentSoft
                  : theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? ParentColors.accent : theme.dividerColor,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 30),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'space.homeLayout.${preset.name}'.tr(),
                    style: ParentTheme.body(14, weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'space.homeLayout.cardsCount'.tr(
                    args: ['${preset.cards.length}'],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(12, color: ParentColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Une ligne de la liste : poignée pour déplacer, la carte avec sa
/// couleur, son état et l'interrupteur. Grisée quand elle est masquée.
class _CardRow extends StatelessWidget {
  const _CardRow({
    required this.card,
    required this.index,
    required this.shown,
    required this.locked,
    required this.onToggle,
  });

  final HomeCard card;
  final int index;
  final bool shown;

  /// Dernière carte affichée : l'interrupteur est bloqué.
  final bool locked;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final info = homeCardInfo(card);
    final colors = homeCardColors(card);

    final status = locked
        ? 'space.homeLayout.lastCard'.tr()
        : shown
        ? 'space.homeLayout.visible'.tr()
        : 'space.homeLayout.hiddenLabel'.tr();

    return ParentCard(
      padding: const EdgeInsets.fromLTRB(4, 10, 8, 10),
      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,
            child: Tooltip(
              message: 'space.homeLayout.drag'.tr(),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  color: ParentColors.textMuted,
                ),
              ),
            ),
          ),
          AnimatedOpacity(
            opacity: shown ? 1 : 0.4,
            duration: const Duration(milliseconds: 200),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(info.icon, color: colors.icon, size: 26),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  info.labelKey.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: shown
                      ? ParentTheme.body(16, weight: FontWeight.w600)
                      : ParentTheme.body(
                          16,
                          weight: FontWeight.w600,
                          color: ParentColors.textMuted,
                        ),
                ),
                const SizedBox(height: 2),
                Text(
                  status,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(
                    13,
                    color: shown ? ParentColors.green : ParentColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Switch(value: shown, onChanged: locked ? null : onToggle),
        ],
      ),
    );
  }
}

/// Petit téléphone qui montre l'accueil de l'enfant : les cartes
/// affichées, dans l'ordre, avec le nombre de cartes par ligne.
class _PhonePreview extends StatelessWidget {
  const _PhonePreview({required this.layout});

  final HomeLayout layout;

  @override
  Widget build(BuildContext context) {
    final cards = layout.visible;
    // « Auto » : 2 par ligne, comme sur un téléphone debout.
    final perRow = layout.perRow == 0 ? 2 : layout.perRow;

    return ExcludeSemantics(
      child: Container(
        width: 240,
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFCDEBF7), Color(0xFFF2FAFD)],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFF2E3A46), width: 3),
        ),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 250),
          alignment: Alignment.topCenter,
          child: GridView.count(
            crossAxisCount: perRow,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: perRow == 2 ? 1.25 : 0.95,
            children: [for (final card in cards) _MiniTile(card: card)],
          ),
        ),
      ),
    );
  }
}

class _MiniTile extends StatelessWidget {
  const _MiniTile({required this.card});

  final HomeCard card;

  @override
  Widget build(BuildContext context) {
    final info = homeCardInfo(card);
    final colors = homeCardColors(card);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Expanded(
            child: FittedBox(child: Icon(info.icon, color: colors.icon)),
          ),
          Text(
            info.labelKey.tr(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 9, color: Color(0xFF2E3A46)),
          ),
        ],
      ),
    );
  }
}
