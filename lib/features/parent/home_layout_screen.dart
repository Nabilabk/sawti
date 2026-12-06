import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/time_of_day.dart';
import '../../data/models/child.dart';
import '../../data/models/home_layout.dart';
import '../../data/repositories/child_repository.dart';
import '../help/help_button.dart';
import '../help/help_topics.dart';
import '../home/access_control.dart';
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
        actions: const [
          HelpButton(
            topic: HelpTopic.homeCards,
            related: [HelpTopic.screenTime, HelpTopic.timeUp],
          ),
        ],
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

  Future<void> _editRule(HomeCard card) async {
    final rule = await showModalBottomSheet<CardRule>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RuleSheet(
        label: homeCardInfo(card).labelKey.tr(),
        rule: _layout.ruleOf(card),
        canWaitRoutine: card != HomeCard.myDay,
      ),
    );
    if (rule != null) await _update(_layout.withRule(card, rule));
  }

  @override
  Widget build(BuildContext context) {
    final visibleCount = _layout.visible.length;
    final usage = ref.watch(usageProvider);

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
            usedToday: usage.total,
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
                rule: _layout.ruleOf(card),
                usedSeconds: usage.of(card),
                onEditRule: () => _editRule(card),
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
    required this.usedToday,
    required this.onChanged,
  });

  final String childName;
  final HomeLayout layout;

  /// Secondes passées aujourd'hui dans l'espace enfant (cet appareil).
  final int usedToday;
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

        // Temps limite pour toute l'app (contrôle parental avancé).
        SectionHeader(title: 'space.access.app_limit'.tr()),
        const SizedBox(height: 10),
        ParentCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('space.access.app_limit_hint'.tr(), style: muted),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final minutes in const <int?>[null, 30, 60, 90, 120])
                    ChoiceChip(
                      label: Text(
                        minutes == null
                            ? 'space.access.no_limit'.tr()
                            : 'space.access.minutes'.tr(args: ['$minutes']),
                      ),
                      selected: layout.appLimit == minutes,
                      onSelected: (_) =>
                          onChanged(layout.withAppLimit(minutes)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: ParentColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'space.access.used_today'.tr(
                        args: ['${(usedToday / 60).round()}'],
                      ),
                      style: muted,
                    ),
                  ),
                ],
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
    required this.rule,
    required this.usedSeconds,
    required this.onEditRule,
  });

  final HomeCard card;
  final int index;
  final bool shown;

  /// Dernière carte affichée : l'interrupteur est bloqué.
  final bool locked;
  final ValueChanged<bool> onToggle;

  /// Contrôle parental de l'espace (plage horaire, limite, routine).
  final CardRule rule;

  /// Secondes passées aujourd'hui dans cet espace.
  final int usedSeconds;
  final VoidCallback onEditRule;

  /// Résumé des règles : « 16:00–18:00 · 30 min/jour · après la routine ».
  String _ruleSummary() => [
    if (rule.hasHours)
      '${formatMinutes(rule.from!)}–${formatMinutes(rule.to!)}',
    if (rule.dailyLimit != null)
      'space.access.per_day'.tr(args: ['${rule.dailyLimit}']),
    if (rule.afterRoutine) 'space.access.after_routine_short'.tr(),
  ].join(' · ');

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
                if (!rule.isEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    _ruleSummary(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ParentTheme.body(13, color: ParentColors.accent),
                  ),
                ],
                if (usedSeconds >= 60)
                  Text(
                    'space.access.used_today'.tr(
                      args: ['${(usedSeconds / 60).round()}'],
                    ),
                    style: ParentTheme.body(12, color: ParentColors.textMuted),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'space.access.rules'.tr(),
            icon: Icon(
              Icons.tune_rounded,
              color: rule.isEmpty
                  ? ParentColors.textMuted
                  : ParentColors.accent,
            ),
            onPressed: onEditRule,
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

/// Feuille « Règles » d'un espace : plage horaire, temps limite par jour,
/// et « après la routine ». Renvoie la nouvelle règle (ou `null` si le
/// parent ferme sans enregistrer). L'espace parent est déjà protégé par le
/// PIN : ces réglages ne se modifient qu'après lui.
class _RuleSheet extends StatefulWidget {
  const _RuleSheet({
    required this.label,
    required this.rule,
    required this.canWaitRoutine,
  });

  final String label;
  final CardRule rule;

  /// « Après la routine » n'a pas de sens pour « Ma journée » elle-même.
  final bool canWaitRoutine;

  @override
  State<_RuleSheet> createState() => _RuleSheetState();
}

class _RuleSheetState extends State<_RuleSheet> {
  late bool _hours = widget.rule.hasHours;
  late int _from = widget.rule.from ?? 16 * 60;
  late int _to = widget.rule.to ?? 18 * 60;
  late int? _limit = widget.rule.dailyLimit;
  late bool _afterRoutine = widget.rule.afterRoutine;

  Future<void> _pick(int minutes, ValueChanged<int> onPicked) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) onPicked(picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final muted = ParentTheme.body(13, color: ParentColors.textMuted);

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'space.access.rules_title'.tr(args: [widget.label]),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),

            // Plage horaire.
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('space.access.hours'.tr()),
              subtitle: Text('space.access.hours_hint'.tr(), style: muted),
              value: _hours,
              onChanged: (value) => setState(() => _hours = value),
            ),
            if (_hours)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(
                        'space.access.from'.tr(args: [formatMinutes(_from)]),
                      ),
                      onPressed: () =>
                          _pick(_from, (m) => setState(() => _from = m)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(
                        'space.access.to'.tr(args: [formatMinutes(_to)]),
                      ),
                      onPressed: () =>
                          _pick(_to, (m) => setState(() => _to = m)),
                    ),
                  ),
                ],
              ),
            const Divider(height: 32),

            // Temps limite par jour.
            Text('space.access.daily_limit'.tr()),
            const SizedBox(height: 4),
            Text('space.access.daily_limit_hint'.tr(), style: muted),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in const <int?>[null, 10, 15, 30, 45, 60])
                  ChoiceChip(
                    label: Text(
                      minutes == null
                          ? 'space.access.no_limit'.tr()
                          : 'space.access.minutes'.tr(args: ['$minutes']),
                    ),
                    selected: _limit == minutes,
                    onSelected: (_) => setState(() => _limit = minutes),
                  ),
              ],
            ),

            // Débloqué après la routine.
            if (widget.canWaitRoutine) ...[
              const Divider(height: 32),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('space.access.after_routine'.tr()),
                subtitle: Text(
                  'space.access.after_routine_hint'.tr(),
                  style: muted,
                ),
                value: _afterRoutine,
                onChanged: (value) => setState(() => _afterRoutine = value),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(
                CardRule(
                  from: _hours ? _from : null,
                  to: _hours ? _to : null,
                  dailyLimit: _limit,
                  afterRoutine: widget.canWaitRoutine && _afterRoutine,
                ),
              ),
              child: Text('space.access.save'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
