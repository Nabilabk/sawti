import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/tts_service.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/pictograms_data.dart';
import 'sample_routine.dart';

/// « Ma journée » : les étapes de la routine sur une ligne qui défile.
/// Étape en cours en grand au centre, étapes faites grisées avec une
/// coche verte, étapes suivantes en petit.
class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key});

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  final Routine _routine = sampleRoutine;

  /// Les pictogrammes de base, par id (les étapes n'y référencent que
  /// l'id ; voir `data/models/routine.dart`).
  static final Map<String, Pictogram> _pictogramsById = {
    for (final pictogram in pictograms) pictogram.id: pictogram,
  };

  /// Numéro de l'étape en cours (0 = la première).
  int _current = 0;

  /// Une clé par étape, pour pouvoir centrer l'étape en cours.
  late final List<GlobalKey> _keys =
      List.generate(_routine.steps.length, (_) => GlobalKey());

  bool get _allDone => _current >= _routine.steps.length;

  @override
  void initState() {
    super.initState();
    _scrollToCurrent();
  }

  /// Fait défiler la ligne pour mettre l'étape en cours au centre.
  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_allDone) return;
      final stepContext = _keys[_current].currentContext;
      if (stepContext == null) return;
      Scrollable.ensureVisible(
        stepContext,
        alignment: 0.5,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  void _speakCurrent() {
    final pictogramId = _routine.steps[_current].pictogramId;
    final label = _pictogramsById[pictogramId]?.labelFr ?? '';
    ref.read(ttsServiceProvider).speak(label, 'fr');
  }

  void _nextStep() {
    setState(() => _current++);
    _scrollToCurrent();
  }

  void _restart() {
    setState(() => _current = 0);
    _scrollToCurrent();
  }

  _StepStatus _statusOf(int index) {
    if (index < _current) return _StepStatus.done;
    if (index == _current) return _StepStatus.current;
    return _StepStatus.upcoming;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_routine.name)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Marge de chaque côté : la première et la dernière
                  // étape peuvent elles aussi venir au centre.
                  final sidePadding = math.max(
                    16.0,
                    constraints.maxWidth / 2 - _StepView.currentSize / 2 - 12,
                  );
                  return Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(horizontal: sidePadding),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          for (var i = 0; i < _routine.steps.length; i++)
                            _StepView(
                              key: _keys[i],
                              pictogram:
                                  _pictogramsById[_routine.steps[i].pictogramId],
                              status: _statusOf(i),
                              onTap: i == _current ? _speakCurrent : null,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: _allDone
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Bravo !',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _restart,
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text('Recommencer'),
                        ),
                      ],
                    )
                  : SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _nextStep,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text("C'est fait"),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _StepStatus { done, current, upcoming }

/// Filtre qui met une image en noir et blanc.
const ColorFilter _greyscale = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
]);

class _StepView extends StatelessWidget {
  const _StepView({
    super.key,
    required this.pictogram,
    required this.status,
    this.onTap,
  });

  static const double currentSize = 220;
  static const double upcomingSize = 110;
  static const double doneSize = 90;

  /// `null` si le pictogramme a été retiré du tableau de l'enfant.
  final Pictogram? pictogram;
  final _StepStatus status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pictogram = this.pictogram;
    final isCurrent = status == _StepStatus.current;
    final isDone = status == _StepStatus.done;
    final size = switch (status) {
      _StepStatus.current => currentSize,
      _StepStatus.upcoming => upcomingSize,
      _StepStatus.done => doneSize,
    };
    final label = pictogram?.labelFr ?? '';

    Widget image = pictogram == null
        ? const Icon(
            Icons.image_not_supported_outlined,
            size: 48,
            color: AppTheme.primary,
          )
        : Image.asset(
            pictogram.image,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Icon(
              Icons.image_not_supported_outlined,
              size: 48,
              color: AppTheme.primary,
            ),
          );

    if (isDone) {
      image = Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: 0.45,
            child: ColorFiltered(colorFilter: _greyscale, child: image),
          ),
          const Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.check_circle_rounded, color: Colors.green, size: 36),
          ),
        ],
      );
    }

    Widget picture = AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      width: size,
      height: size,
      padding: EdgeInsets.all(isCurrent ? 16 : 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: isCurrent
            ? Border.all(color: AppTheme.primary, width: 4)
            : null,
      ),
      child: image,
    );

    if (isCurrent) {
      picture = Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTheme.radius),
          child: picture,
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          picture,
          const SizedBox(height: 12),
          Text(
            label,
            style: isCurrent
                ? textTheme.headlineMedium
                : textTheme.titleSmall?.copyWith(
                    color: isDone ? Colors.black38 : null,
                  ),
          ),
        ],
      ),
    );
  }
}