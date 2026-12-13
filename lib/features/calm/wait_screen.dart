import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback_service.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../../core/widgets/visual_timer.dart';
import '../settings/settings_provider.dart';

/// « J'attends » (coin calme) : un minuteur visuel pour les moments
/// d'attente (salle d'attente, son tour, le repas qui cuit…). L'enfant
/// (ou l'adulte) choisit la durée, puis un grand disque se vide
/// doucement : l'enfant voit combien de temps il reste, sans chiffres
/// qui défilent ni bip. À la fin : la phrase et le son de réussite
/// choisis par le parent (rien si le son est coupé).
///
/// En plus des durées proposées, « Autre durée » permet de choisir le
/// temps qu'on veut (de 15 s à 60 min). Les dernières durées choisies
/// ainsi (4 au plus) restent proposées sur cet appareil ; « Supprimer des
/// durées » permet de les retirer.
class WaitScreen extends ConsumerStatefulWidget {
  const WaitScreen({super.key});

  /// Durées proposées, en minutes.
  static const List<int> choices = [1, 2, 5, 10];

  /// Bornes de la durée libre, en secondes.
  static const int minSeconds = 15;
  static const int maxSeconds = 60 * 60;

  /// Clé des durées libres (en secondes, la plus récente d'abord) sur
  /// l'appareil.
  static const String customListKey = 'wait_custom_list';

  /// Ancienne clé (une seule durée libre), reprise au premier lancement.
  static const String customKey = 'wait_custom_seconds';

  /// Nombre de durées libres gardées.
  static const int maxCustom = 4;

  /// Vrai si [d] fait partie des durées proposées.
  static bool isChoice(Duration d) =>
      d.inSeconds % 60 == 0 && choices.contains(d.inMinutes);

  /// « 3 min », « 45 s » ou « 2 min 30 s ».
  static String label(Duration d) {
    final m = d.inMinutes;
    final sec = d.inSeconds % 60;
    if (sec == 0) return 'calm.minutes'.tr(args: ['$m']);
    if (m == 0) return 'calm.wait_seconds'.tr(args: ['$sec']);
    return 'calm.wait_min_sec'.tr(args: ['$m', '$sec']);
  }

  @override
  ConsumerState<WaitScreen> createState() => _WaitScreenState();
}

class _WaitScreenState extends ConsumerState<WaitScreen> {
  /// Durée choisie, ou `null` tant que l'enfant n'a pas choisi.
  Duration? _duration;

  /// Durées libres choisies sur cet appareil, la plus récente d'abord.
  List<Duration> _customs = [];

  /// Mode « Supprimer des durées » : une croix sur chaque durée libre.
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final saved = [
        ...?prefs.getStringList(WaitScreen.customListKey),
        // Ancienne version : une seule durée.
        if (prefs.getInt(WaitScreen.customKey) case final old?) '$old',
      ];
      final seen = <int>{};
      _customs = [
        for (final text in saved)
          if (int.tryParse(text) case final seconds?
              when seconds >= WaitScreen.minSeconds &&
                  seconds <= WaitScreen.maxSeconds &&
                  !WaitScreen.isChoice(Duration(seconds: seconds)) &&
                  seen.add(seconds))
            Duration(seconds: seconds),
      ].take(WaitScreen.maxCustom).toList();
    } on Object {
      // Pas de préférences (tests) : seulement les durées proposées.
    }
  }

  Future<void> _saveCustoms() async {
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setStringList(WaitScreen.customListKey, [
        for (final d in _customs) '${d.inSeconds}',
      ]);
      await prefs.remove(WaitScreen.customKey);
    } on Object {
      // Pas de préférences : les durées marchent quand même.
    }
  }

  /// Appui long sur une durée libre : la supprimer, après confirmation.
  Future<void> _confirmRemove(Duration duration) async {
    final label = WaitScreen.label(duration);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('calm.wait_delete'.tr(args: [label])),
        content: Text('calm.wait_delete_confirm'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('calm.wait_delete_yes'.tr()),
          ),
        ],
      ),
    );
    if (ok == true && mounted) _remove(duration);
  }

  void _remove(Duration duration) {
    setState(() {
      _customs = [..._customs]..remove(duration);
      if (_customs.isEmpty) _editing = false;
    });
    unawaited(_saveCustoms());
  }

  bool _paused = false;
  bool _done = false;

  /// Change à chaque départ : le disque repart plein.
  int _run = 0;

  void _start(Duration duration) {
    final language = context.locale.languageCode;
    setState(() {
      _duration = duration;
      _paused = false;
      _done = false;
      _run++;
    });
    unawaited(
      ref.read(ttsServiceProvider).speak('calm.wait_say'.tr(), language),
    );
  }

  Future<void> _finished() async {
    if (!mounted) return;
    setState(() => _done = true);
    await ref
        .read(feedbackServiceProvider)
        .celebrate(context.locale.languageCode);
  }

  /// « Autre durée » : minutes et secondes avec de grands boutons − et +.
  Future<void> _chooseCustom() async {
    final chosen = await showDialog<Duration>(
      context: context,
      builder: (context) => _CustomDurationDialog(
        initial: _customs.firstOrNull ?? const Duration(minutes: 3),
      ),
    );
    if (chosen == null || !mounted) return;
    if (!WaitScreen.isChoice(chosen)) {
      setState(() {
        _editing = false;
        _customs = [
          chosen,
          ..._customs.where((d) => d != chosen),
        ].take(WaitScreen.maxCustom).toList();
      });
      await _saveCustoms();
    }
    if (mounted) _start(chosen);
  }

  void _reset() => setState(() {
    _duration = null;
    _done = false;
    _paused = false;
  });

  @override
  Widget build(BuildContext context) {
    final duration = _duration;
    return Scaffold(
      appBar: AppBar(title: Text('calm.wait'.tr())),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: duration == null ? _chooser(context) : _timer(duration),
            ),
          ),
        ),
      ),
    );
  }

  /// Le choix de la durée : de grandes cartes, avec un petit disque plus
  /// ou moins plein, puis « Autre durée ».
  Widget _chooser(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          'calm.wait_question'.tr(),
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final m in WaitScreen.choices)
              _DurationCard(
                label: 'calm.minutes'.tr(args: ['$m']),
                fill: m / WaitScreen.choices.last,
                onTap: () => _start(Duration(minutes: m)),
              ),
            for (final custom in _customs)
              _DurationCard(
                label: WaitScreen.label(custom),
                fill: (custom.inSeconds / (WaitScreen.choices.last * 60)).clamp(
                  0.05,
                  1.0,
                ),
                onTap: _editing ? () => _remove(custom) : () => _start(custom),
                onLongPress: _editing ? null : () => _confirmRemove(custom),
                deleteTooltip: _editing
                    ? 'calm.wait_delete'.tr(args: [WaitScreen.label(custom)])
                    : null,
              ),
            if (!_editing)
              _DurationCard(
                label: 'calm.wait_custom'.tr(),
                icon: Icons.tune_rounded,
                onTap: _chooseCustom,
              ),
          ],
        ),
        // Retirer d'anciennes durées libres (caché derrière un bouton, pour
        // qu'un enfant ne les efface pas en voulant les choisir).
        if (_customs.isNotEmpty) ...[
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => setState(() => _editing = !_editing),
            icon: Icon(
              _editing ? Icons.check_rounded : Icons.delete_outline_rounded,
            ),
            label: Text(
              _editing ? 'calm.wait_manage_done'.tr() : 'calm.wait_manage'.tr(),
            ),
          ),
          if (_editing)
            Text(
              'calm.wait_manage_hint'.tr(),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
        ],
      ],
    );
  }

  /// Le grand disque qui se vide, et les boutons Pause / Arrêter.
  Widget _timer(Duration duration) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          _done ? 'calm.wait_done'.tr() : 'calm.wait_now'.tr(),
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: 24),
        Semantics(
          label: 'calm.wait'.tr(),
          value: WaitScreen.label(duration),
          child: VisualTimer(
            key: ValueKey(_run),
            duration: duration,
            paused: _paused,
            size: 240,
            onFinished: _finished,
          ),
        ),
        const SizedBox(height: 16),
        if (!_done)
          Text(
            'calm.wait_hint'.tr(),
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
        const SizedBox(height: 24),
        if (_done)
          BigButton(
            label: 'calm.restart'.tr(),
            icon: Icons.replay_rounded,
            onPressed: _reset,
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 16,
            children: [
              BigButton(
                label: _paused
                    ? 'calm.count_resume'.tr()
                    : 'calm.count_pause'.tr(),
                icon: _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                onPressed: () => setState(() => _paused = !_paused),
              ),
              BigButton(
                label: 'calm.stop'.tr(),
                icon: Icons.stop_rounded,
                onPressed: _reset,
              ),
            ],
          ),
      ],
    );
  }
}

/// Une carte de durée : un petit disque plus ou moins plein (ou une
/// icône) et son libellé.
class _DurationCard extends StatelessWidget {
  const _DurationCard({
    required this.label,
    required this.onTap,
    this.fill,
    this.icon,
    this.deleteTooltip,
    this.onLongPress,
  });

  /// Appui long (durées libres) : proposer de la supprimer.
  final VoidCallback? onLongPress;

  final String label;
  final VoidCallback onTap;
  final double? fill;
  final IconData? icon;

  /// Mode suppression : une croix rouge, et toucher la carte la retire.
  final String? deleteTooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final deleting = deleteTooltip != null;
    final card = SizedBox(
      width: 140,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 64,
                    child: fill != null
                        ? CircularProgressIndicator(
                            value: fill,
                            strokeWidth: 16,
                            color: primary,
                            backgroundColor: primary.withValues(alpha: 0.15),
                          )
                        : Icon(icon, size: 56, color: primary),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!deleting) return card;
    final error = theme.colorScheme.error;
    return Semantics(
      button: true,
      label: deleteTooltip,
      excludeSemantics: true,
      child: Tooltip(
        message: deleteTooltip,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            card,
            PositionedDirectional(
              top: -6,
              end: -6,
              child: IgnorePointer(
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: error,
                  child: Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: theme.colorScheme.onError,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fenêtre « Autre durée » : minutes (0 à 60) et secondes (par 15 s).
class _CustomDurationDialog extends StatefulWidget {
  const _CustomDurationDialog({required this.initial});

  final Duration initial;

  @override
  State<_CustomDurationDialog> createState() => _CustomDurationDialogState();
}

class _CustomDurationDialogState extends State<_CustomDurationDialog> {
  /// Durée en secondes, toujours entre 15 s et 60 min, par pas de 15 s.
  late int _total = _clamp(widget.initial.inSeconds ~/ 15 * 15);

  int get _minutes => _total ~/ 60;
  int get _seconds => _total % 60;

  static int _clamp(int seconds) =>
      seconds.clamp(WaitScreen.minSeconds, WaitScreen.maxSeconds);

  void _add(int seconds) => setState(() => _total = _clamp(_total + seconds));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('calm.wait_custom_title'.tr(), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Stepper(
            label: 'calm.wait_unit_minutes'.tr(),
            value: '$_minutes',
            onMinus: _total - 60 >= WaitScreen.minSeconds
                ? () => _add(-60)
                : null,
            onPlus: _total + 60 <= WaitScreen.maxSeconds
                ? () => _add(60)
                : null,
          ),
          const SizedBox(height: 16),
          _Stepper(
            label: 'calm.wait_unit_seconds'.tr(),
            value: '$_seconds',
            onMinus: _total > WaitScreen.minSeconds ? () => _add(-15) : null,
            onPlus: _total < WaitScreen.maxSeconds ? () => _add(15) : null,
          ),
          const SizedBox(height: 16),
          Text(
            WaitScreen.label(Duration(seconds: _total)),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, Duration(seconds: _total)),
          child: Text('calm.start'.tr()),
        ),
      ],
    );
  }
}

/// Une valeur entre deux grands boutons − et +.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(label, style: textTheme.titleMedium),
        const SizedBox(height: 8),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              iconSize: 32,
              tooltip: 'calm.wait_less'.tr(),
              onPressed: onMinus,
              icon: const Icon(Icons.remove_rounded),
            ),
            SizedBox(
              width: 72,
              child: Text(
                value,
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium,
              ),
            ),
            IconButton.filledTonal(
              iconSize: 32,
              tooltip: 'calm.wait_more'.tr(),
              onPressed: onPlus,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ],
    );
  }
}
