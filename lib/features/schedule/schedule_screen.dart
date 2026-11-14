import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/visual_timer.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/routine_repository.dart';
import 'package:easy_localization/easy_localization.dart';

/// « Ma journée » : les étapes de la routine de l'enfant actif, lues
/// depuis Firestore (voir [routinesProvider]).
class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  /// Choisit la routine à suivre selon l'heure : matin avant midi, soir
  /// à partir de 18 h, après-midi entre les deux. S'il n'y a pas de
  /// routine pour ce moment-là, on prend la première de la liste.
  static Routine? _selectRoutine(List<Routine> routines) {
    if (routines.isEmpty) return null;
    final hour = DateTime.now().hour;
    final moment = hour < 12
        ? 'matin'
        : hour < 18
        ? 'apres-midi'
        : 'soir';
    return routines.firstWhere(
      (routine) => routine.moment == moment,
      orElse: () => routines.first,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);

    return routines.when(
      loading: () => const _SchedulePlaceholder(
        child: CircularProgressIndicator(),
      ),
      error: (_, _) =>  _SchedulePlaceholder(
        child: Text(
          'my_day.load_error'.tr(),
          textAlign: TextAlign.center,
        ),
      ),
      data: (list) {
        final routine = _selectRoutine(list);
        if (routine == null) {
          return _SchedulePlaceholder(
            child: Text(
              'my_day.no_routine'.tr(),
              textAlign: TextAlign.center,
            ),
          );
        }
        return _RoutineSchedule(key: ValueKey(routine.id), routine: routine);
      },
    );
  }
}

/// Écran simple pour le chargement, une erreur ou l'absence de routine.
class _SchedulePlaceholder extends StatelessWidget {
  const _SchedulePlaceholder({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('my_day.title'.tr())),
      body: SafeArea(
        child: Center(
          child: Padding(padding: const EdgeInsets.all(24), child: child),
        ),
      ),
    );
  }
}

/// Les étapes de [routine] sur une ligne qui défile. Étape en cours en
/// grand au centre, étapes faites grisées avec une coche verte, étapes
/// suivantes en petit.
class _RoutineSchedule extends ConsumerStatefulWidget {
  const _RoutineSchedule({super.key, required this.routine});

  final Routine routine;

  @override
  ConsumerState<_RoutineSchedule> createState() => _RoutineScheduleState();
}

class _RoutineScheduleState extends ConsumerState<_RoutineSchedule> {
  /// Numéro de l'étape en cours (0 = la première).
  int _current = 0;

  /// Une clé par étape, pour pouvoir centrer l'étape en cours.
  late final List<GlobalKey> _keys =
      List.generate(widget.routine.steps.length, (_) => GlobalKey());

  bool get _allDone => _current >= widget.routine.steps.length;

  /// Le minuteur de l'étape en cours est arrivé à zéro.
  bool _timerFinished = false;

  /// Mis en pause par le parent (appui long sur le minuteur).
  bool _paused = false;

  /// Clé de sauvegarde : une par jour et par routine, pour que
  /// l'avancement reparte à zéro le lendemain.
  String get _progressKey {
    final today = DateTime.now();
    final date =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    return 'routine_progress_${widget.routine.id}_$date';
  }

  @override
  void initState() {
    super.initState();
    _scrollToCurrent();
    _loadProgress();
  }

  /// Relit l'avancement du jour, s'il existe, pour ne pas le perdre si
  /// l'app s'est fermée en cours de route.
  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_progressKey);
    if (saved == null || saved <= 0 || !mounted) return;
    setState(() => _current = saved.clamp(0, widget.routine.steps.length));
    _scrollToCurrent();
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_progressKey, _current);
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

    void _speakCurrent(Map<String, Pictogram> pictogramsById) {
    final lang = context.locale.languageCode;
    final picto = pictogramsById[widget.routine.steps[_current].pictogramId];
    final label = (lang == 'ar' ? picto?.labelAr : picto?.labelFr) ?? '';
    ref.read(ttsServiceProvider).speak(label, lang);
  }

  void _nextStep() {
    setState(() {
      _current++;
      _timerFinished = false;
    });
    _scrollToCurrent();
    _saveProgress();
  }

  /// Pause ou reprend le minuteur. Réservé au parent : déclenché
  /// seulement par un appui long, jamais par un simple appui.
  void _toggleTimer() {
    setState(() => _paused = !_paused);
  }

  void _restart() {
    setState(() => _current = 0);
    _scrollToCurrent();
    _saveProgress();
  }

  _StepStatus _statusOf(int index) {
    if (index < _current) return _StepStatus.done;
    if (index == _current) return _StepStatus.current;
    return _StepStatus.upcoming;
  }
    /// Titre traduit selon le moment ; sinon le nom écrit par le parent.
  String get _title => switch (widget.routine.moment) {
        'matin' => 'my_day.morning'.tr(),
        'apres-midi' => 'my_day.afternoon'.tr(),
        'soir' => 'my_day.evening'.tr(),
        _ => widget.routine.name,
      };

  @override
  Widget build(BuildContext context) {
    final pictograms = ref.watch(pictogramsProvider).value ?? const [];
    final pictogramsById = {
      for (final pictogram in pictograms) pictogram.id: pictogram,
    };

    return Scaffold(
      appBar: AppBar(title: Text(_title)),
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
                          for (var i = 0; i < widget.routine.steps.length; i++)
                            _StepView(
                              key: _keys[i],
                              pictogram: pictogramsById[widget
                                  .routine
                                  .steps[i]
                                  .pictogramId],
                              status: _statusOf(i),
                              onTap: i == _current
                                  ? () => _speakCurrent(pictogramsById)
                                  : null,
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
                        const _BravoStar(),
                        const SizedBox(height: 8),
                        Text(
                          'my_day.bravo'.tr(),
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _restart,
                          icon: const Icon(Icons.replay_rounded),
                          label: Text('my_day.restart'.tr()),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onLongPress: _toggleTimer,
                          child: VisualTimer(
                            key: ValueKey(_current),
                            duration: Duration(
                              minutes: widget
                                  .routine
                                  .steps[_current]
                                  .durationMinutes,
                            ),
                            paused: _paused,
                            onFinished: () =>
                                setState(() => _timerFinished = true),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          child: AnimatedScale(
                            scale: _timerFinished ? 1.08 : 1.0,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut,
                            child: FilledButton.icon(
                              onPressed: _nextStep,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.green,
                              ),
                              icon: const Icon(Icons.check_rounded),
                              label: Text('my_day.done'.tr()),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _StepStatus { done, current, upcoming }

/// Étoile qui apparaît doucement quand la routine est terminée.
/// Pas de son : seulement une animation visuelle.
class _BravoStar extends StatefulWidget {
  const _BravoStar();

  @override
  State<_BravoStar> createState() => _BravoStarState();
}

class _BravoStarState extends State<_BravoStar> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _visible ? 1 : 0,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutBack,
      child: const Icon(Icons.star_rounded, color: Colors.amber, size: 96),
    );
  }
}

/// Filtre qui met une image en noir et blanc.
const ColorFilter _greyscale = ColorFilter.matrix(<double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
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
    final lang = context.locale.languageCode;
    final label =
        (lang == 'ar' ? pictogram?.labelAr : pictogram?.labelFr) ?? '';

    // PictogramImage gère à la fois les images de assets/ (pictogrammes
    // de base) et les photos prises par le parent (data:...;base64,...).
    Widget image = pictogram == null
        ? const Icon(
            Icons.image_not_supported_outlined,
            size: 48,
            color: AppTheme.primary,
          )
        : PictogramImage(pictogram.image);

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
            child: Icon(
              Icons.check_circle_rounded,
              color: Colors.green,
              size: 36,
            ),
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
      // FittedBox : sur un écran bas (petit téléphone, mode paysage),
      // la carte rétrécit légèrement plutôt que de déborder.
      child: FittedBox(
        fit: BoxFit.scaleDown,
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
      ),
    );
  }
}
