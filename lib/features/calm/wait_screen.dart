import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/feedback_service.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../../core/widgets/visual_timer.dart';

/// « J'attends » (coin calme) : un minuteur visuel pour les moments
/// d'attente (salle d'attente, son tour, le repas qui cuit…). L'enfant
/// (ou l'adulte) choisit la durée, puis un grand disque se vide
/// doucement : l'enfant voit combien de temps il reste, sans chiffres
/// qui défilent ni bip. À la fin : la phrase et le son de réussite
/// choisis par le parent (rien si le son est coupé).
class WaitScreen extends ConsumerStatefulWidget {
  const WaitScreen({super.key});

  /// Durées proposées, en minutes.
  static const List<int> choices = [1, 2, 5, 10];

  @override
  ConsumerState<WaitScreen> createState() => _WaitScreenState();
}

class _WaitScreenState extends ConsumerState<WaitScreen> {
  /// Durée choisie, ou `null` tant que l'enfant n'a pas choisi.
  int? _minutes;
  bool _paused = false;
  bool _done = false;

  /// Change à chaque départ : le disque repart plein.
  int _run = 0;

  void _start(int minutes) {
    final language = context.locale.languageCode;
    setState(() {
      _minutes = minutes;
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

  void _reset() => setState(() {
    _minutes = null;
    _done = false;
    _paused = false;
  });

  @override
  Widget build(BuildContext context) {
    final minutes = _minutes;
    return Scaffold(
      appBar: AppBar(title: Text('calm.wait'.tr())),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: minutes == null ? _chooser(context) : _timer(minutes),
            ),
          ),
        ),
      ),
    );
  }

  /// Le choix de la durée : 4 grandes cartes, avec un petit disque plus
  /// ou moins plein.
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
              SizedBox(
                width: 140,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _start(m),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          ExcludeSemantics(
                            child: SizedBox.square(
                              dimension: 64,
                              child: CircularProgressIndicator(
                                value: m / WaitScreen.choices.last,
                                strokeWidth: 16,
                                color: theme.colorScheme.primary,
                                backgroundColor: theme.colorScheme.primary
                                    .withValues(alpha: 0.15),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'calm.minutes'.tr(args: ['$m']),
                            style: theme.textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  /// Le grand disque qui se vide, et les boutons Pause / Arrêter.
  Widget _timer(int minutes) {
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
          value: 'calm.minutes'.tr(args: ['$minutes']),
          child: VisualTimer(
            key: ValueKey(_run),
            duration: Duration(minutes: minutes),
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
