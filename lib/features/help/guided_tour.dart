import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:showcaseview/showcaseview.dart';

import '../../app/parent_theme.dart';
import '../parent/auth_service.dart';
import '../settings/settings_provider.dart';

/// Les étapes de la visite guidée de l'espace parent : un onglet de la
/// barre de navigation par étape, dans l'ordre de la barre.
enum TourStep { home, routines, pictograms, progress, account }

/// Visite guidée de l'espace parent (paquet showcaseview). Elle démarre
/// seule à la première connexion du parent sur cet appareil, et peut être
/// relancée depuis l'écran « Aide ».
class GuidedTour {
  GuidedTour._();

  /// Portée showcaseview propre à l'espace parent.
  static const String scope = 'parent-tour';

  static final Map<TourStep, GlobalKey> _keys = {
    for (final step in TourStep.values)
      step: GlobalKey(debugLabel: 'tour-${step.name}'),
  };

  static GlobalKey keyOf(TourStep step) => _keys[step]!;

  static List<GlobalKey> get keys => [
    for (final step in TourStep.values) keyOf(step),
  ];

  /// La visite est vue une fois par compte parent sur cet appareil.
  static String doneKey(String uid) => 'guided_tour_done_$uid';
}

/// Demande de relancer la visite (bouton « Revoir la visite guidée »).
class TourRequestNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void replay() => state++;
}

final tourRequestProvider = NotifierProvider<TourRequestNotifier, int>(
  TourRequestNotifier.new,
);

/// Enveloppe l'accueil du parent : enregistre la visite et la lance à la
/// première connexion, quand aucune fenêtre n'est ouverte par-dessus
/// (le choix du code parent passe d'abord).
class GuidedTourHost extends ConsumerStatefulWidget {
  const GuidedTourHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<GuidedTourHost> createState() => _GuidedTourHostState();
}

class _GuidedTourHostState extends ConsumerState<GuidedTourHost> {
  late final ShowcaseView _showcase;
  Timer? _waiter;
  String? _uid;

  @override
  void initState() {
    super.initState();
    _showcase = ShowcaseView.register(
      scope: GuidedTour.scope,
      // Pas de bulle qui rebondit ; pas de zoom si les animations sont
      // coupées dans les réglages.
      disableMovingAnimation: true,
      disableScaleAnimation: !ref.read(settingsProvider).animationsActives,
      onFinish: _markDone,
      onDismiss: (_) => _markDone(),
    );
    // Le compte du parent peut arriver juste après l'ouverture.
    ref.listenManual(
      currentParentProvider,
      (_, next) => _startFirstTime(next.value?.id),
      fireImmediately: true,
    );
  }

  /// Première connexion de ce parent sur cet appareil : lance la visite.
  void _startFirstTime(String? uid) {
    if (uid == null || uid.isEmpty || uid == _uid) return;
    _uid = uid;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(GuidedTour.doneKey(uid)) ?? false) return;
    _startWhenFree();
  }

  /// Attend que l'écran soit au premier plan (pas de fenêtre du code
  /// parent ouverte) pendant deux secondes de suite, puis lance la visite.
  void _startWhenFree() {
    _waiter?.cancel();
    var freeTicks = 0;
    _waiter = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
      freeTicks = isCurrent ? freeTicks + 1 : 0;
      if (freeTicks < 2) return;
      timer.cancel();
      _showcase.startShowCase(GuidedTour.keys);
    });
  }

  void _markDone() {
    final uid = _uid;
    if (uid == null || !mounted) return;
    ref.read(sharedPreferencesProvider).setBool(GuidedTour.doneKey(uid), true);
  }

  @override
  void dispose() {
    _waiter?.cancel();
    // Pas de ref ici : seule la portée showcaseview est libérée.
    _showcase.unregister();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tourRequestProvider, (_, _) => _startWhenFree());
    return widget.child;
  }
}

/// Une étape de la visite autour d'une icône de la barre de navigation.
class TourTarget extends StatelessWidget {
  const TourTarget({super.key, required this.step, required this.child});

  final TourStep step;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final index = step.index;
    final count = TourStep.values.length;
    final isLast = index == count - 1;
    final actionText = ParentTheme.body(
      13,
      weight: FontWeight.w600,
      color: ParentColors.ink,
    );
    return Showcase(
      key: GuidedTour.keyOf(step),
      scope: GuidedTour.scope,
      title:
          '${'help.tour.${step.name}.title'.tr()} · '
          '${'help.tour.step'.tr(args: ['${index + 1}', '$count'])}',
      description: 'help.tour.${step.name}.text'.tr(),
      titleTextStyle: ParentTheme.display(17),
      descTextStyle: ParentTheme.body(14.5, color: ParentColors.textMuted),
      titleTextDirection: Directionality.of(context),
      descriptionTextDirection: Directionality.of(context),
      tooltipBackgroundColor: ParentColors.surface,
      textColor: ParentColors.text,
      overlayOpacity: 0.6,
      targetPadding: const EdgeInsets.all(8),
      targetBorderRadius: BorderRadius.circular(16),
      tooltipActionConfig: const TooltipActionConfig(
        alignment: MainAxisAlignment.end,
        actionGap: 8,
      ),
      tooltipActions: [
        TooltipActionButton(
          type: TooltipDefaultActionType.skip,
          name: 'help.tour.skip'.tr(),
          backgroundColor: ParentColors.surface,
          textStyle: actionText.copyWith(color: ParentColors.textMuted),
        ),
        if (index > 0)
          TooltipActionButton(
            type: TooltipDefaultActionType.previous,
            name: 'help.tour.previous'.tr(),
            backgroundColor: ParentColors.accentSoft,
            textStyle: actionText,
          ),
        TooltipActionButton(
          type: TooltipDefaultActionType.next,
          name: isLast ? 'help.tour.end'.tr() : 'help.tour.next'.tr(),
          backgroundColor: ParentColors.ink,
          textStyle: actionText.copyWith(color: Colors.white),
        ),
      ],
      child: child,
    );
  }
}
