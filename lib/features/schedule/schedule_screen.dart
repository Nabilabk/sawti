import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../core/widgets/visual_timer.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/progress.dart';
import '../../data/models/routine.dart';
import '../../data/models/story.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/repositories/story_repository.dart';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;

import '../../data/repositories/choice_board_repository.dart';
import '../boards/reward_widgets.dart';
import '../boards/train_page.dart';
import '../counting/train_widgets.dart';
import '../communication/sentence_state.dart';
import '../games/game_finish.dart';
import '../parent/space/parent_space_widgets.dart'
    show routineStepsDoneProvider;
import '../settings/settings_provider.dart';
import '../../core/time_of_day.dart';
import '../../core/widgets/picto_label.dart';

/// « Ma journée » : les étapes de la routine de l'enfant actif, lues
/// depuis Firestore (voir [routinesProvider]).
class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  /// Choisit la routine à suivre selon l'heure : matin avant midi, soir
  /// à partir de 18 h, après-midi entre les deux. S'il n'y a pas de
  /// routine pour ce moment-là, on prend la première de la liste.
  static Routine? _selectRoutine(List<Routine> routines) {
    if (routines.isEmpty) return null;
    final moment = momentOfDay(DateTime.now());
    return routines.firstWhere(
      (routine) => routine.moment == moment,
      orElse: () => routines.first,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);

    return routines.when(
      loading: () =>
          const _SchedulePlaceholder(child: CircularProgressIndicator()),
      error: (_, _) => _SchedulePlaceholder(
        child: Text('my_day.load_error'.tr(), textAlign: TextAlign.center),
      ),
      data: (list) {
        final routine = _selectRoutine(list);
        if (routine == null) {
          return _SchedulePlaceholder(
            child: Text('my_day.no_routine'.tr(), textAlign: TextAlign.center),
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
    return TrainPage(
      title: 'my_day.title'.tr(),
      trailing: const [MyWeekButton()],
      child: Center(
        child: Padding(padding: const EdgeInsets.all(24), child: child),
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
  late final List<GlobalKey> _keys = List.generate(
    widget.routine.steps.length,
    (_) => GlobalKey(),
  );

  bool get _allDone => _current >= widget.routine.steps.length;

  /// Le minuteur de l'étape en cours est arrivé à zéro.
  bool _timerFinished = false;

  /// Mis en pause par le parent (appui long sur le minuteur).
  bool _paused = false;

  /// Récompense choisie aujourd'hui à la fin de la routine, ou `null`.
  String? _rewardId;

  /// Début de la routine, pour le temps moyen par routine (écran Progrès).
  DateTime _startedAt = DateTime.now();

  /// Étoiles gagnées pour une routine terminée.
  static const int routineStars = 3;

  /// Clé de sauvegarde : une par jour et par routine, pour que
  /// l'avancement reparte à zéro le lendemain.
  String get _progressKey {
    final today = DateTime.now();
    final date =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    return 'routine_progress_${widget.routine.id}_$date';
  }

  /// La récompense choisie, gardée comme l'avancement : l'enfant ne la
  /// choisit qu'une fois, même si l'app se ferme.
  String get _rewardKey => '${_progressKey}_recompense';

  String _labelOf(Pictogram p) =>
      context.locale.languageCode == 'ar' ? p.labelAr : p.labelFr;

  /// « D'abord » la routine, « Ensuite » la récompense : l'enfant choisit.
  Future<void> _chooseReward(Pictogram reward) async {
    if (_rewardId != null) return;
    setState(() => _rewardId = reward.id);
    unawaited(ref.read(voicePlayerProvider).playApplause());
    final text = 'boards.now'.tr(args: [_labelOf(reward)]);
    unawaited(
      ref.read(ttsServiceProvider).speak(text, context.locale.languageCode),
    );
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(choiceBoardRepositoryProvider);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_rewardKey, reward.id);
    if (child != null) {
      await repository?.recordChoice(
        child.id,
        'routine:${widget.routine.id}',
        reward.id,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollToCurrent();
    _loadProgress();
  }

  /// Relit l'avancement du jour, s'il existe, pour ne pas le perdre si
  /// l'app s'est fermée en cours de route.
  @override
  void didUpdateWidget(_RoutineSchedule oldWidget) {
    super.didUpdateWidget(oldWidget);
    // La routine enregistrée en ligne est arrivée après l'ouverture de
    // l'écran (ou a avancé sur un autre appareil) : on reprend là.
    final online = widget.routine
        .stepsDoneOn(DateTime.now())
        .clamp(0, widget.routine.steps.length);
    if (online > _current) {
      setState(() => _current = online);
      _scrollToCurrent();
    }
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final local = prefs.getInt(_progressKey) ?? 0;
    // Le meilleur entre l'appareil et la routine enregistrée en ligne.
    final online = widget.routine.stepsDoneOn(DateTime.now());
    final saved = local > online ? local : online;
    if (saved <= 0 || !mounted) return;
    setState(() {
      _current = saved.clamp(0, widget.routine.steps.length);
      _rewardId = prefs.getString(_rewardKey);
    });
    _scrollToCurrent();
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_progressKey, _current);
    // Le widget Android « Ma journée » passe à l'étape suivante.
    ref.invalidate(routineStepsDoneProvider(widget.routine.id));
    final repository = ref.read(routineRepositoryProvider);
    final childId = ref.read(selectedChildProvider)?.id;
    if (repository != null && childId != null) {
      await repository.saveProgress(childId, widget.routine.id, _current);
    }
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
    // Clochette à chaque étape ; les applaudissements à la fin.
    if (_current + 1 < widget.routine.steps.length) {
      unawaited(ref.read(voicePlayerProvider).playSuccess());
    }
    setState(() {
      _current++;
      _timerFinished = false;
    });
    _scrollToCurrent();
    _saveProgress();
    if (_allDone) _onRoutineDone();
  }

  /// Fin de routine : enregistrée dans les progrès (étoiles), puis message
  /// doux si un nouvel autocollant est débloqué.
  Future<void> _onRoutineDone() async {
    unawaited(ref.read(voicePlayerProvider).playApplause());
    final stickers = await recordActivity(
      ref,
      type: progressTypeRoutine,
      name: widget.routine.name,
      stars: routineStars,
      duration: DateTime.now().difference(_startedAt),
    );
    if (!mounted) return;
    await showNewStickers(context, stickers);
    if (!mounted || widget.routine.rewardIds.isEmpty) return;
    await ref
        .read(ttsServiceProvider)
        .speak('boards.choose_reward'.tr(), context.locale.languageCode);
  }

  /// Pause ou reprend le minuteur. Réservé au parent : déclenché
  /// seulement par un appui long, jamais par un simple appui.
  void _toggleTimer() {
    setState(() => _paused = !_paused);
  }

  void _restart() {
    _startedAt = DateTime.now();
    setState(() {
      _current = 0;
      _rewardId = null;
    });
    unawaited(
      SharedPreferences.getInstance().then((p) => p.remove(_rewardKey)),
    );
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

  /// Ouvre l'histoire liée à l'étape [index] (avant de la commencer), ou
  /// `null` si l'étape n'en a pas, si elle est faite, ou si l'histoire a
  /// été supprimée.
  VoidCallback? _storyOpener(int index, Set<String> storyIds) {
    final storyId = widget.routine.steps[index].storyId;
    if (storyId.isEmpty ||
        !storyIds.contains(storyId) ||
        _statusOf(index) == _StepStatus.done) {
      return null;
    }
    return () => context.push(AppRoutes.readStory(storyId));
  }

  @override
  Widget build(BuildContext context) {
    final pictograms = ref.watch(pictogramsProvider).value ?? const [];
    final pictogramsById = {
      for (final pictogram in pictograms) pictogram.id: pictogram,
    };
    final settings = ref.watch(settingsProvider);
    final total = widget.routine.steps.length;
    // Récompenses : activités et aliments de l'app compris.
    final allById = {for (final p in ref.watch(allPictogramsProvider)) p.id: p};
    final rewards = [for (final id in widget.routine.rewardIds) ?allById[id]];
    final reward = rewards.where((p) => p.id == _rewardId).firstOrNull;
    final showRewards = _allDone && rewards.isNotEmpty;
    final storyIds = {
      for (final story in ref.watch(storiesProvider).value ?? const <Story>[])
        story.id,
    };

    // La mascotte dit l'étape en cours, puis fête la fin.
    final step = _allDone
        ? null
        : pictogramsById[widget.routine.steps[_current].pictogramId];
    final bubble = !_allDone
        ? (step == null ? _title : 'boards.now'.tr(args: [_labelOf(step)]))
        : showRewards && reward == null
        ? 'boards.choose_reward'.tr()
        : reward != null
        ? 'boards.now'.tr(args: [_labelOf(reward)])
        : 'my_day.bravo'.tr();

    return TrainPage(
      title: _title,
      bubble: bubble,
      bubbleHint: _allDone ? null : 'my_day.press_done'.tr(),
      hop: _allDone,
      trailing: const [MyWeekButton()],
      child: Column(
        children: [
          const SizedBox(height: 10),
          _StepProgress(
            total: total,
            done: _current.clamp(0, total),
            animation: settings.duration(const Duration(milliseconds: 400)),
          ),
          // Écran bas : pas de mascotte, la question est écrite ici.
          if (showRewards &&
              reward == null &&
              MediaQuery.sizeOf(context).height < TrainPage.shortHeight)
            Text(
              'boards.choose_reward'.tr(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          if (showRewards)
            Expanded(
              child: reward == null
                  ? ChoiceGrid(
                      options: rewards,
                      label: _labelOf,
                      animation: settings.duration(
                        const Duration(milliseconds: 300),
                      ),
                      onChoose: _chooseReward,
                    )
                  : BigChoice(
                      pictogram: reward,
                      label: 'boards.now'.tr(args: [_labelOf(reward)]),
                    ),
            )
          else
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide =
                      constraints.maxWidth >= 900 &&
                      constraints.maxWidth > constraints.maxHeight;
                  if (wide) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          runSpacing: 16,
                          children: [
                            const _Engine(),
                            for (var i = 0; i < total; i++)
                              _StepView(
                                key: _keys[i],
                                index: i,
                                pictogram:
                                    pictogramsById[widget
                                        .routine
                                        .steps[i]
                                        .pictogramId],
                                onOpenStory: _storyOpener(i, storyIds),
                                status: _statusOf(i),
                                animation: settings.duration(
                                  const Duration(milliseconds: 300),
                                ),
                                onTap: i == _current
                                    ? () => _speakCurrent(pictogramsById)
                                    : null,
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                  // Marge de chaque côté : la première et la dernière
                  // étape peuvent elles aussi venir au centre.
                  final sidePadding = math.max(
                    16.0,
                    constraints.maxWidth / 2 - _StepView.currentSize / 2 - 24,
                  );
                  return Center(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: EdgeInsets.symmetric(
                        horizontal: sidePadding,
                        vertical: 16,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const _Engine(),
                          for (var i = 0; i < total; i++)
                            _StepView(
                              key: _keys[i],
                              index: i,
                              pictogram:
                                  pictogramsById[widget
                                      .routine
                                      .steps[i]
                                      .pictogramId],
                              onOpenStory: _storyOpener(i, storyIds),
                              status: _statusOf(i),
                              animation: settings.duration(
                                const Duration(milliseconds: 300),
                              ),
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
          // « Ensuite » : ce qui attend l'enfant à la fin.
          // (Pas en paysage sur un téléphone : les étapes d'abord.)
          if (!_allDone &&
              rewards.isNotEmpty &&
              MediaQuery.sizeOf(context).height >= 500)
            RewardStrip(rewards: rewards, label: _labelOf),
          // Pendant le choix, toute la place est pour les récompenses.
          if (!showRewards || reward != null)
            _BottomPanel(
              child: _allDone
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (reward == null) ...[
                          _BravoStars(
                            animation: settings.duration(
                              const Duration(milliseconds: 600),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'my_day.bravo'.tr(),
                            style: Theme.of(context).textTheme.headlineLarge,
                          ),
                          const SizedBox(height: 16),
                        ],
                        TrainButton(
                          label: 'my_day.restart'.tr(),
                          icon: Icons.replay_rounded,
                          filled: false,
                          onPressed: _restart,
                        ),
                      ],
                    )
                  : Row(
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
                        const SizedBox(width: 16),
                        Expanded(
                          child: AnimatedScale(
                            scale: _timerFinished ? 1.05 : 1.0,
                            duration: settings.duration(
                              const Duration(milliseconds: 300),
                            ),
                            curve: Curves.easeOut,
                            child: TrainButton(
                              label: 'my_day.done'.tr(),
                              icon: Icons.check_rounded,
                              onPressed: _nextStep,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}

enum _StepStatus { done, current, upcoming }

/// Vert doux du bouton « Fini ! » et des coches.
const Color _doneGreen = Color(0xFF5FA777);

/// Progression de la routine : une pastille par étape (faites en vert,
/// en cours en violet) et « 3 / 7 ».
class _StepProgress extends StatelessWidget {
  const _StepProgress({
    required this.total,
    required this.done,
    required this.animation,
  });

  final int total;
  final int done;
  final Duration animation;

  @override
  Widget build(BuildContext context) {
    const primary = TrainColors.violet;
    return Semantics(
      label: '$done / $total',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  for (var i = 0; i < total; i++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: animation,
                        height: 10,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          color: i < done
                              ? _doneGreen
                              : i == done
                              ? primary
                              : primary.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '$done / $total',
              // En arabe aussi : « 0 / 3 », pas « 3 / 0 ».
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800, color: primary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carte blanche du bas : minuteur et bouton « Fini ! »,
/// ou le « Bravo » de fin de routine.
class _BottomPanel extends StatelessWidget {
  const _BottomPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Au bout de la ligne : la place du nuage du coin calme.
      padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 96, 16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: trainCard(),
        child: child,
      ),
    );
  }
}

/// Trois étoiles qui apparaissent doucement quand la routine est terminée
/// (tout de suite si les animations sont coupées).
class _BravoStars extends StatelessWidget {
  const _BravoStars({required this.animation});

  final Duration animation;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: animation * (1 + i * 0.4),
            curve: Curves.easeOutBack,
            builder: (context, value, child) =>
                Transform.scale(scale: value, child: child),
            child: Icon(
              Icons.star_rounded,
              color: Colors.amber,
              size: i == 1 ? 96 : 72,
            ),
          ),
      ],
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

/// La locomotive, devant la première étape : elle tire la journée.
class _Engine extends StatelessWidget {
  const _Engine();

  @override
  Widget build(BuildContext context) => Padding(
    // À la hauteur des roues des wagons (le mot est dessous).
    padding: const EdgeInsets.only(bottom: 56),
    child: Transform.flip(
      flipX: Directionality.of(context) == TextDirection.ltr,
      child: const Locomotive(width: 84),
    ),
  );
}

/// Une étape dans son wagon : en grand (étape en cours), en petit (à
/// venir) ou grisée avec une coche (faite).
class _StepView extends StatelessWidget {
  const _StepView({
    super.key,
    required this.index,
    required this.pictogram,
    required this.status,
    required this.animation,
    this.onTap,
    this.onOpenStory,
  });

  /// Place dans la routine : couleur du wagon.
  final int index;

  /// Ouvre l'histoire liée à l'étape, ou `null` si elle n'en a pas.
  final VoidCallback? onOpenStory;

  /// Durée des animations (zéro si le parent les a coupées).
  final Duration animation;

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
              color: _doneGreen,
              size: 36,
            ),
          ),
        ],
      );
    }

    final (color, shadow) = isDone
        ? (const Color(0xFFDDE1E4), const Color(0xFFC3C9D0))
        : TrainColors.wagons[index % TrainColors.wagons.length];
    final wheel = DecoratedBox(
      decoration: const BoxDecoration(
        color: TrainColors.wheel,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(dimension: isCurrent ? 26 : 16),
    );

    Widget picture = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: animation,
          curve: Curves.easeInOut,
          width: size,
          height: size,
          padding: EdgeInsets.all(isCurrent ? 12 : 7),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(isCurrent ? 30 : 20),
            border: Border.all(
              color: isCurrent ? TrainColors.violet : Colors.transparent,
              width: isCurrent ? 5 : 0,
            ),
            boxShadow: [BoxShadow(color: shadow, offset: const Offset(0, 4))],
          ),
          child: Container(
            padding: EdgeInsets.all(isCurrent ? 10 : 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(isCurrent ? 20 : 14),
            ),
            child: image,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            wheel,
            SizedBox(width: size * 0.4),
            wheel,
          ],
        ),
      ],
    );

    if (isCurrent) {
      picture = Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(30),
          child: picture,
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      // FittedBox : sur un écran bas (petit téléphone, mode paysage),
      // la carte rétrécit légèrement plutôt que de déborder.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            picture,
            const SizedBox(height: 6),
            PictoLabel(
              label,
              style: isCurrent
                  ? textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    )
                  : textTheme.titleSmall?.copyWith(
                      color: isDone ? Colors.black38 : null,
                    ),
            ),
            if (onOpenStory != null) ...[
              const SizedBox(height: 8),
              IconButton.filledTonal(
                tooltip: 'stories.routine.open_story'.tr(),
                iconSize: isCurrent ? 40 : 28,
                onPressed: onOpenStory,
                icon: const Icon(Icons.menu_book_rounded),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Le bouton « Ma semaine » en haut de « Ma journée ».
class MyWeekButton extends StatelessWidget {
  const MyWeekButton({super.key});

  @override
  Widget build(BuildContext context) {
    return TrainRoundButton(
      tooltip: 'agenda.myWeek'.tr(),
      icon: Icons.calendar_view_week_rounded,
      onPressed: () => context.push(AppRoutes.myWeek),
    );
  }
}
