import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:just_audio/just_audio.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/mood_repository.dart';
import '../../data/repositories/alert_repository.dart';
import '../settings/settings_provider.dart';
import 'calm_strategies.dart';

/// Un niveau du thermomètre : sa couleur et son visage.
typedef _Level = ({int level, Color color, IconData icon});

const List<_Level> _levels = [
  (level: 1, color: Color(0xFF7BC67E), icon: Icons.sentiment_very_satisfied),
  (level: 2, color: Color(0xFFB5D86A), icon: Icons.sentiment_satisfied),
  (level: 3, color: Color(0xFFF6D55C), icon: Icons.sentiment_neutral),
  (level: 4, color: Color(0xFFF4A259), icon: Icons.sentiment_dissatisfied),
  (level: 5, color: Color(0xFFE76F51), icon: Icons.sentiment_very_dissatisfied),
];

/// Texte foncé, lisible sur toutes les couleurs (même en mode sombre).
const Color _ink = Color(0xFF2E3A46);

/// Attend la fin de la voix (8 s au plus, si le navigateur ne répond pas).
Future<void> _waitVoice(TtsService tts) =>
    tts.waitUntilDone().timeout(const Duration(seconds: 8), onTimeout: () {});

/// De doux applaudissements (rien si le son est coupé : une courte pause).
Future<void> _playApplause(WidgetRef ref) async {
  final settings = ref.read(settingsProvider);
  if (!settings.sonActive) {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    return;
  }
  final player = AudioPlayer();
  try {
    await player.setAsset('assets/sounds/applause.mp3');
    await player.setVolume(settings.volume);
    await player.play();
  } catch (error) {
    debugPrint('Applaudissements impossibles : $error');
  } finally {
    await player.dispose();
  }
}

/// Thermomètre des émotions : cinq bandes de couleur, du vert (calme) au
/// rouge (très fâché). L'enfant touche son niveau : il est enregistré avec
/// l'heure, la voix le dit, puis une fenêtre au centre propose de l'aide :
/// activités douces aux niveaux 2 et 3, stratégies du parent aux niveaux
/// 4 et 5.
class ThermometerScreen extends ConsumerStatefulWidget {
  const ThermometerScreen({super.key});

  @override
  ConsumerState<ThermometerScreen> createState() => _ThermometerScreenState();
}

class _ThermometerScreenState extends ConsumerState<ThermometerScreen> {
  /// Le niveau touché (les autres bandes sont alors pâlies et bloquées).
  int? _chosen;

  Future<void> _save(int level) async {
    final repository = ref.read(moodRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    try {
      await repository.recordLevel(childId: child.id, level: level);
    } catch (error) {
      debugPrint('Niveau du thermomètre non enregistré : $error');
    }
  }

  /// Ce qu'on propose pour chaque niveau.
  List<CalmStrategy> _optionsFor(int level) {
    final soundOn = ref.read(settingsProvider).sonActive;
    final parent = ref.read(calmStrategiesProvider);
    final base = switch (level) {
      1 => const <CalmStrategy>[],
      2 => const [CalmStrategy.play, CalmStrategy.listen, CalmStrategy.breathe],
      3 => const [
        CalmStrategy.breathe,
        CalmStrategy.listen,
        CalmStrategy.pause,
        CalmStrategy.play,
      ],
      _ => [
        for (final s in CalmStrategy.parentChoices)
          if (parent.contains(s)) s,
      ],
    };
    return [
      for (final s in base)
        if (s != CalmStrategy.listen || soundOn) s,
    ];
  }

  Future<void> _choose(_Level l) async {
    if (_chosen != null) return;
    setState(() => _chosen = l.level);
    unawaited(_save(l.level));

    final language = context.locale.languageCode;
    final tts = ref.read(ttsServiceProvider);
    final label = 'calm.thermo_level_${l.level}'.tr();
    final options = _optionsFor(l.level);

    // Niveau 1 (ou rien à proposer) : merci, puis retour.
    if (options.isEmpty) {
      await tts.speak('$label. ${'calm.thermo_thanks'.tr()}', language);
      await _waitVoice(tts);
      if (!mounted) return;
      context.pop();
      return;
    }

    // 1. La voix dit le niveau, et on attend qu'elle ait fini.
    await tts.speak(label, language);
    await _waitVoice(tts);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    // 2. La fenêtre d'aide apparaît au centre, avec sa question.
    final strong = l.level >= 4;
    final question = strong
        ? 'calm.thermo_help'.tr()
        : 'calm.thermo_offer'.tr();
    unawaited(tts.speak(question, language));
    final picked = await showDialog<CalmStrategy>(
      context: context,
      barrierDismissible: strong,
      builder: (_) => _HelpDialog(
        level: l,
        question: question,
        options: options,
        showNoThanks: !strong,
      ),
    );
    if (!mounted) return;

    switch (picked) {
      case null:
        // Niveaux 4-5 fermés sans choisir : on peut toucher à nouveau.
        // Niveaux 2-3 « Non merci » : retour au coin calme.
        if (strong) {
          setState(() => _chosen = null);
        } else {
          context.pop();
        }
      case CalmStrategy.breathe:
        context.pushReplacement(AppRoutes.calmBreathing);
      case CalmStrategy.listen:
        context.pushReplacement(AppRoutes.calmSounds);
      case CalmStrategy.play:
        context.go(AppRoutes.games);
      case CalmStrategy.hug || CalmStrategy.pause || CalmStrategy.drink:
        context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final textTheme = Theme.of(context).textTheme;
    final speed = settings.duration(const Duration(milliseconds: 250));

    Widget band(_Level l) {
      final selected = _chosen == l.level;
      final dimmed = _chosen != null && !selected;
      final label = 'calm.thermo_level_${l.level}'.tr();
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Semantics(
            button: true,
            selected: selected,
            label: label,
            child: GestureDetector(
              onTap: () => _choose(l),
              child: AnimatedOpacity(
                duration: speed,
                opacity: dimmed ? 0.35 : 1,
                child: AnimatedContainer(
                  duration: speed,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: l.color,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: selected ? _ink : Colors.transparent,
                      width: 4,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(l.icon, size: 48, color: _ink),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ExcludeSemantics(
                          child: Text(
                            label,
                            style: textTheme.headlineSmall?.copyWith(
                              color: _ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('calm.thermometer'.tr())),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(
                'calm.thermo_question'.tr(),
                textAlign: TextAlign.center,
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Le tube et la boule du thermomètre.
                    ExcludeSemantics(
                      child: Column(
                        children: [
                          Expanded(
                            child: Container(
                              width: 28,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    for (final l in _levels.reversed) l.color,
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _levels.first.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Les cinq niveaux : 5 en haut, 1 en bas.
                    Expanded(
                      child: Column(
                        children: [
                          for (final l in _levels.reversed) band(l),
                          const SizedBox(height: 28),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La fenêtre d'aide, au centre de l'écran, avec la couleur du niveau.
/// Trois temps : choisir une aide, la faire (grand pictogramme et phrase
/// dite à voix haute), puis « Bravo » avec des applaudissements.
class _HelpDialog extends ConsumerStatefulWidget {
  const _HelpDialog({
    required this.level,
    required this.question,
    required this.options,
    required this.showNoThanks,
  });

  final _Level level;
  final String question;
  final List<CalmStrategy> options;
  final bool showNoThanks;

  @override
  ConsumerState<_HelpDialog> createState() => _HelpDialogState();
}

class _HelpDialogState extends ConsumerState<_HelpDialog> {
  /// L'aide choisie qui se fait sans écran (câlin, pause, boire).
  CalmStrategy? _action;

  /// L'enfant a appuyé sur « J'ai fini ».
  bool _bravo = false;

  /// Le parent a été prévenu (aide qui a besoin d'un adulte).
  bool _notified = false;

  void _pick(CalmStrategy strategy) {
    if (strategy.opensScreen) {
      Navigator.of(context).pop(strategy);
      return;
    }
    setState(() => _action = strategy);
    ref
        .read(ttsServiceProvider)
        .speak(strategy.say, context.locale.languageCode);
    if (strategy.needsAdult) _notifyParent(strategy);
  }

  /// Envoie une alerte au parent : « votre enfant a besoin d'un câlin ».
  void _notifyParent(CalmStrategy strategy) {
    final repository = ref.read(alertRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    repository.send(
      childId: child.id,
      need: strategy.id,
      level: widget.level.level,
    );
    setState(() => _notified = true);
  }

  Future<void> _finish() async {
    final action = _action;
    setState(() => _bravo = true);
    await _playApplause(ref);
    if (!mounted) return;
    Navigator.of(context).pop(action);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final speed = ref
        .watch(settingsProvider)
        .duration(const Duration(milliseconds: 250));
    final action = _action;

    final Widget body;
    if (_bravo) {
      body = Column(
        key: const ValueKey('bravo'),
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(
            child: Text('👏', style: TextStyle(fontSize: 72)),
          ),
          const SizedBox(height: 12),
          Text(
            'calm.thermo_bravo'.tr(),
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall,
          ),
        ],
      );
    } else if (action != null) {
      body = Column(
        key: ValueKey(action),
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 180,
            height: 180,
            child: PictogramImage(action.picto),
          ),
          const SizedBox(height: 16),
          Text(
            action.say,
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall,
          ),
          if (_notified) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.mark_email_read_outlined),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'calm.parent_notified'.tr(),
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          BigButton(
            label: 'calm.thermo_finished'.tr(),
            icon: Icons.check,
            onPressed: _finish,
          ),
        ],
      );
    } else {
      body = Column(
        key: const ValueKey('choices'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final s in widget.options)
                SizedBox(
                  width: 140,
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _pick(s),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          children: [
                            SizedBox(
                              width: 96,
                              height: 96,
                              child: PictogramImage(s.picto),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              s.label,
                              textAlign: TextAlign.center,
                              style: textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (widget.showNoThanks) ...[
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'calm.thermo_no_thanks'.tr(),
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ],
      );
    }

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Bandeau de la couleur du niveau touché.
              Container(
                width: double.infinity,
                color: widget.level.color,
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(widget.level.icon, size: 40, color: _ink),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        widget.question,
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(color: _ink),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: AnimatedSwitcher(duration: speed, child: body),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
