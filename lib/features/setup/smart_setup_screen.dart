import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/widgets/child_avatar.dart';
import '../../data/models/child.dart';
import '../../data/models/home_layout.dart';
import '../../data/models/sensory_settings.dart';
import '../../data/models/setup_answers.dart';
import '../../data/repositories/child_repository.dart';
import '../settings/settings_provider.dart';

/// Configuration intelligente : 5 questions en images sur l'enfant, puis
/// « Voici ce que nous avons réglé pour Mango » avec chaque réglage
/// modifiable avant de valider.
///
/// L'âge n'est pas redemandé : il vient de la fiche de l'enfant.
///
/// Jamais imposé : le parent le lance quand il veut, depuis la carte
/// « Régler l'app pour … » de l'accueil parent, après l'ajout d'un enfant
/// (message « Régler l'app »), ou depuis la fiche de l'enfant (« Refaire le
/// questionnaire »). [childId] : l'enfant à régler (l'enfant actif s'il est
/// vide). [thenHome] : à la fin, aller à l'accueil de l'enfant.
class SmartSetupScreen extends ConsumerStatefulWidget {
  const SmartSetupScreen({super.key, this.childId, this.thenHome = false});

  final String? childId;
  final bool thenHome;

  @override
  ConsumerState<SmartSetupScreen> createState() => _SmartSetupScreenState();
}

/// Les 5 questions, dans l'ordre.
enum _Question { speech, reading, sound, motion, touch }

class _SmartSetupScreenState extends ConsumerState<SmartSetupScreen> {
  SetupAnswers? _answers;

  /// Question affichée ; `null` : le récapitulatif.
  _Question? _question = _Question.speech;

  /// Réglages proposés dans le récapitulatif (modifiables).
  SensorySettings? _settings;
  HomePreset _preset = HomePreset.intermediate;
  bool _saving = false;

  /// Pendant le petit temps où la réponse choisie s'affiche cochée.
  bool _advancing = false;

  Child? _child(List<Child> children) {
    final id = widget.childId;
    if (id == null || id.isEmpty) return ref.read(selectedChildProvider);
    for (final child in children) {
      if (child.id == id) return child;
    }
    return null;
  }

  /// La réponse s'affiche cochée un court instant, puis la question
  /// suivante arrive.
  Future<void> _answer(SetupAnswers answers) async {
    if (_advancing) return;
    setState(() {
      _answers = answers;
      _advancing = true;
    });
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (!mounted) return;
    setState(() => _advancing = false);
    _next();
  }

  void _next() {
    final question = _question;
    if (question == null) return;
    if (question.index + 1 < _Question.values.length) {
      setState(() => _question = _Question.values[question.index + 1]);
    } else {
      _showSummary();
    }
  }

  void _back() {
    final question = _question;
    if (question == null) {
      setState(() => _question = _Question.values.last);
    } else if (question.index > 0) {
      setState(() => _question = _Question.values[question.index - 1]);
    } else {
      _leave();
    }
  }

  /// Calcule les réglages conseillés et ouvre le récapitulatif.
  void _showSummary() {
    final answers = _answers ?? const SetupAnswers();
    setState(() {
      _settings = answers.recommend(
        ref
            .read(settingsProvider.notifier)
            .settingsFor(
              widget.childId ?? ref.read(selectedChildProvider)?.id ?? "",
            ),
      );
      _preset = answers.preset;
      _question = null;
    });
  }

  void _leave() {
    if (widget.thenHome) {
      context.go(AppRoutes.home);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.parent);
    }
  }

  Future<void> _apply(Child child) async {
    final settings = _settings;
    if (settings == null || _saving) return;
    setState(() => _saving = true);
    ref.read(settingsProvider.notifier).replaceFor(child.id, settings);
    final repository = ref.read(childRepositoryProvider);
    try {
      // Marche sans Internet : l'écriture part au retour du réseau.
      await repository?.saveSetup(
        child.id,
        _answers ?? const SetupAnswers(),
        child.homeLayout.withPreset(_preset),
      );
    } catch (_) {
      // Les réglages de l'appareil sont déjà appliqués ; l'accueil sera
      // réglé au prochain essai.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('setup.saved'.tr(args: [child.firstName]))),
      );
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final children = ref.watch(childrenProvider).value ?? const <Child>[];
    final child = _child(children);
    if (child == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Premier affichage : réponses déjà données. L'âge vient toujours de
    // la fiche de l'enfant.
    _answers ??= (child.setup ?? const SetupAnswers()).copyWith(
      age: AgeGroup.fromAge(child.age),
    );
    final answers = _answers!;
    final question = _question;
    final animations = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );

    final Widget page = question == null
        ? _Summary(
            key: const ValueKey('summary'),
            child: child,
            settings: _settings!,
            preset: _preset,
            onSettings: (s) => setState(() => _settings = s),
            onPreset: (p) => setState(() => _preset = p),
          )
        : _QuestionPage(
            key: ValueKey(question),
            child: child,
            question: question,
            answers: answers,
            onAnswer: _answer,
          );

    return PopScope(
      canPop: question == _Question.values.first,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('setup.title'.tr(args: [child.firstName])),
          leading: IconButton(
            tooltip: 'setup.back'.tr(),
            icon: const BackButtonIcon(),
            onPressed: _back,
          ),
          actions: [
            if (question != null)
              TextButton(onPressed: _leave, child: Text('setup.later'.tr())),
          ],
          bottom: question == null
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(28),
                  child: _Progress(step: question.index),
                ),
        ),
        bottomNavigationBar: question == null
            ? SafeArea(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                  decoration: const BoxDecoration(
                    color: ParentColors.surface,
                    border: Border(top: BorderSide(color: ParentColors.border)),
                  ),
                  child: Row(
                    children: [
                      Flexible(
                        child: TextButton.icon(
                          onPressed: () => setState(
                            () => _question = _Question.values.first,
                          ),
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(
                            'setup.edit_answers'.tr(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _saving ? null : () => _apply(child),
                          icon: const Icon(Icons.check_rounded),
                          label: Text(
                            'setup.validate'.tr(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            : SafeArea(
                // Précédent / Suivant : revenir à une question, ou passer
                // à la suivante en gardant la réponse cochée.
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                  decoration: const BoxDecoration(
                    color: ParentColors.surface,
                    border: Border(top: BorderSide(color: ParentColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: question.index > 0 ? _back : null,
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: Text(
                            'setup.back'.tr(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _advancing ? null : _next,
                          // La flèche suit le sens de lecture (arabe).
                          icon: const Icon(Icons.arrow_forward_rounded),
                          iconAlignment: IconAlignment.end,
                          label: Text(
                            question == _Question.values.last
                                ? 'setup.see_summary'.tr()
                                : 'setup.next'.tr(),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: animations
                  ? AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0.06, 0),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: page,
                    )
                  : page,
            ),
          ),
        ),
      ),
    );
  }
}

/// La barre d'avancement : un segment par question, et « Question 2 sur 5 ».
class _Progress extends StatelessWidget {
  const _Progress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    final total = _Question.values.length;
    final label = 'setup.step'.tr(args: ['${step + 1}', '$total']);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        child: Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= step
                        ? ParentColors.accent
                        : ParentColors.accentSoft,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 12),
            Text(
              '${step + 1}/$total',
              style: ParentTheme.body(13, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une réponse possible : une image (pictogramme ou icône) et un texte.
class _Choice {
  const _Choice({
    required this.label,
    required this.selected,
    required this.answers,
    this.image,
    this.icon,
    this.color = ParentColors.accentSoft,
  });

  final String label;
  final bool selected;
  final SetupAnswers answers;
  final String? image;
  final IconData? icon;
  final Color color;
}

class _QuestionPage extends StatelessWidget {
  const _QuestionPage({
    super.key,
    required this.child,
    required this.question,
    required this.answers,
    required this.onAnswer,
  });

  final Child child;
  final _Question question;
  final SetupAnswers answers;
  final ValueChanged<SetupAnswers> onAnswer;

  List<_Choice> _choices() {
    final a = answers;
    return switch (question) {
      _Question.speech => [
        _Choice(
          label: 'setup.speech_yes'.tr(),
          icon: Icons.record_voice_over_rounded,
          color: ParentColors.greenSoft,
          selected: a.speech == Speech.yes,
          answers: a.copyWith(speech: Speech.yes),
        ),
        _Choice(
          label: 'setup.speech_fewWords'.tr(),
          icon: Icons.chat_bubble_outline_rounded,
          color: ParentColors.amberSoft,
          selected: a.speech == Speech.fewWords,
          answers: a.copyWith(speech: Speech.fewWords),
        ),
        _Choice(
          label: 'setup.speech_no'.tr(),
          icon: Icons.voice_over_off_rounded,
          color: ParentColors.purpleSoft,
          selected: a.speech == Speech.no,
          answers: a.copyWith(speech: Speech.no),
        ),
      ],
      _Question.reading => [
        _Choice(
          label: 'setup.reading_yes'.tr(),
          icon: Icons.menu_book_rounded,
          color: ParentColors.greenSoft,
          selected: a.reading == Reading.yes,
          answers: a.copyWith(reading: Reading.yes),
        ),
        _Choice(
          label: 'setup.reading_someWords'.tr(),
          icon: Icons.abc_rounded,
          color: ParentColors.amberSoft,
          selected: a.reading == Reading.someWords,
          answers: a.copyWith(reading: Reading.someWords),
        ),
        _Choice(
          label: 'setup.reading_no'.tr(),
          image: 'assets/pictograms/jouer.webp',
          color: ParentColors.purpleSoft,
          selected: a.reading == Reading.no,
          answers: a.copyWith(reading: Reading.no),
        ),
      ],
      _Question.sound => [
        _Choice(
          label: 'setup.sensitive_yes'.tr(),
          image: 'assets/pictograms/ecouter.webp',
          color: ParentColors.amberSoft,
          selected: a.soundSensitive,
          answers: a.copyWith(soundSensitive: true),
        ),
        _Choice(
          label: 'setup.sensitive_no'.tr(),
          image: 'assets/pictograms/content.webp',
          color: ParentColors.greenSoft,
          selected: !a.soundSensitive,
          answers: a.copyWith(soundSensitive: false),
        ),
      ],
      _Question.motion => [
        _Choice(
          label: 'setup.sensitive_yes'.tr(),
          icon: Icons.motion_photos_off_rounded,
          color: ParentColors.amberSoft,
          selected: a.motionSensitive,
          answers: a.copyWith(motionSensitive: true),
        ),
        _Choice(
          label: 'setup.sensitive_no'.tr(),
          image: 'assets/pictograms/content.webp',
          color: ParentColors.greenSoft,
          selected: !a.motionSensitive,
          answers: a.copyWith(motionSensitive: false),
        ),
      ],
      _Question.touch => [
        _Choice(
          label: 'setup.touch_yes'.tr(),
          icon: Icons.touch_app_rounded,
          color: ParentColors.greenSoft,
          selected: a.touchEasy,
          answers: a.copyWith(touchEasy: true),
        ),
        _Choice(
          label: 'setup.touch_no'.tr(),
          icon: Icons.back_hand_outlined,
          color: ParentColors.amberSoft,
          selected: !a.touchEasy,
          answers: a.copyWith(touchEasy: false),
        ),
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final choices = _choices();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            ChildAvatar(
              firstName: child.firstName,
              photo: child.photo,
              avatar: child.avatar,
              radius: 28,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'setup.q_${question.name}'.tr(args: [child.firstName]),
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.info_outline_rounded,
              size: 18,
              color: ParentColors.textMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'setup.why_${question.name}'.tr(),
                style: ParentTheme.body(14, color: ParentColors.textMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        for (final choice in choices) ...[
          _ChoiceTile(choice: choice, onTap: () => onAnswer(choice.answers)),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// Une réponse : une grande ligne avec son image, son texte et une coche.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.choice, required this.onTap});

  final _Choice choice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selected = choice.selected;
    final radius = BorderRadius.circular(ParentTheme.radius);
    return Semantics(
      button: true,
      selected: selected,
      label: choice.label,
      excludeSemantics: true,
      child: Material(
        color: selected ? ParentColors.accentSoft : ParentColors.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 84),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? ParentColors.accent : ParentColors.border,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: choice.color,
                    shape: BoxShape.circle,
                  ),
                  child: choice.image != null
                      ? PictogramImage(choice.image!)
                      : Icon(choice.icon, size: 32, color: ParentColors.ink),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    choice.label,
                    style: ParentTheme.body(17, weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 28,
                  color: selected ? ParentColors.ink : ParentColors.border,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// « Voici ce que nous avons réglé pour Mango » : chaque réglage reste
/// modifiable avant de valider.
class _Summary extends StatelessWidget {
  const _Summary({
    super.key,
    required this.child,
    required this.settings,
    required this.preset,
    required this.onSettings,
    required this.onPreset,
  });

  final Child child;
  final SensorySettings settings;
  final HomePreset preset;
  final ValueChanged<SensorySettings> onSettings;
  final ValueChanged<HomePreset> onPreset;

  String _sizeLabel(TailleImages taille) => switch (taille) {
    TailleImages.petite => 'settings.size_small'.tr(),
    TailleImages.moyenne => 'settings.size_medium'.tr(),
    TailleImages.grande => 'settings.size_large'.tr(),
  };

  Widget _switch({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      secondary: IconBadge(icon: icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      value: value,
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final s = settings;
    final vertical = MediaQuery.textScalerOf(context).scale(10) > 11;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Center(
          child: ChildAvatar(
            firstName: child.firstName,
            photo: child.photo,
            avatar: child.avatar,
            radius: 36,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'setup.summary_title'.tr(args: [child.firstName]),
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: 6),
        Text(
          'setup.age_from_profile'.tr(args: ['${child.age}']),
          textAlign: TextAlign.center,
          style: ParentTheme.body(13, color: ParentColors.textMuted),
        ),
        const SizedBox(height: 6),
        Text(
          'setup.summary_hint'.tr(),
          textAlign: TextAlign.center,
          style: ParentTheme.body(14, color: ParentColors.textMuted),
        ),
        const SizedBox(height: 20),
        Overline('setup.home_cards'.tr()),
        const SizedBox(height: 8),
        for (final p in HomePreset.values) ...[
          _PresetTile(
            preset: p,
            selected: p == preset,
            onTap: () => onPreset(p),
          ),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 12),
        Overline('setup.section_sound'.tr()),
        const SizedBox(height: 8),
        ParentCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _switch(
                icon: Icons.volume_up_rounded,
                title: 'settings.sound'.tr(),
                value: s.sonActive,
                onChanged: (v) => onSettings(s.copyWith(sonActive: v)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Icon(
                      Icons.volume_mute_rounded,
                      color: ParentColors.textMuted,
                    ),
                    Expanded(
                      child: Slider(
                        value: s.volume,
                        label: 'settings.volume'.tr(),
                        onChanged: s.sonActive
                            ? (v) => onSettings(s.copyWith(volume: v))
                            : null,
                      ),
                    ),
                    const Icon(
                      Icons.volume_up_rounded,
                      color: ParentColors.textMuted,
                    ),
                  ],
                ),
              ),
              _switch(
                icon: Icons.animation_rounded,
                title: 'settings.animations'.tr(),
                value: s.animationsActives,
                onChanged: (v) => onSettings(s.copyWith(animationsActives: v)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Overline('setup.section_display'.tr()),
        const SizedBox(height: 8),
        ParentCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text(
                  'settings.image_size'.tr(),
                  style: ParentTheme.body(15, weight: FontWeight.w600),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: SegmentedButton<TailleImages>(
                  showSelectedIcon: false,
                  direction: vertical ? Axis.vertical : Axis.horizontal,
                  segments: [
                    for (final t in TailleImages.values)
                      ButtonSegment(value: t, label: Text(_sizeLabel(t))),
                  ],
                  selected: {s.tailleImages},
                  onSelectionChanged: (sel) =>
                      onSettings(s.copyWith(tailleImages: sel.first)),
                ),
              ),
              _switch(
                icon: Icons.image_outlined,
                title: 'settings.pictos_only'.tr(),
                subtitle: 'settings.pictos_only_hint'.tr(),
                value: s.pictosSeuls,
                onChanged: (v) => onSettings(s.copyWith(pictosSeuls: v)),
              ),
              _switch(
                icon: Icons.keyboard_alt_outlined,
                title: 'settings.write_tab'.tr(),
                subtitle: 'settings.write_tab_hint'.tr(),
                value: s.ongletEcrire,
                onChanged: (v) => onSettings(s.copyWith(ongletEcrire: v)),
              ),
              _switch(
                icon: Icons.highlight_alt_rounded,
                title: 'settings.scanning'.tr(),
                subtitle: 'settings.scanning_hint'.tr(),
                value: s.balayage,
                onChanged: (v) => onSettings(s.copyWith(balayage: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Un préréglage de l'accueil : nom, nombre de cartes et ce qu'il montre.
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
    final radius = BorderRadius.circular(ParentTheme.radius);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? ParentColors.accentSoft : ParentColors.surface,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? ParentColors.accent : ParentColors.border,
                width: selected ? 2.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? ParentColors.ink : ParentColors.textMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${'space.homeLayout.${preset.name}'.tr()} · '
                        '${'space.homeLayout.cardsCount'.tr(args: ['${preset.cards.length}'])}',
                        style: ParentTheme.body(15, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'setup.preset_${preset.name}_hint'.tr(),
                        style: ParentTheme.body(
                          13,
                          color: ParentColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
