import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/widgets/deferred_screen.dart';
import '../help/guided_tour.dart';
import '../progress/progress_screen.dart' deferred as progress;
import 'child_pictograms_screen.dart';
import 'routines_screen.dart';
import 'space/account_tab.dart';
import 'space/dashboard_tab.dart';
import 'space/parent_space_widgets.dart';

/// Espace du parent connecté : cinq onglets (Accueil, Routines, Pictos,
/// Progrès, Compte). Barre en bas sur téléphone, barre latérale sur
/// tablette. Chaque onglet garde sa position quand on change d'onglet.
class ParentHomeScreen extends ConsumerWidget {
  const ParentHomeScreen({super.key});

  /// Largeur à partir de laquelle la barre passe sur le côté (tablette).
  static const double railBreakpoint = 720;

  /// L'onglet « Progrès » (graphiques) est chargé seulement à l'ouverture.
  static final List<Widget> _tabs = [
    const DashboardTab(),
    const RoutinesScreen(),
    const ChildPictogramsScreen(),
    DeferredScreen(
      load: () => progress.loadLibrary(),
      builder: () => progress.ProgressScreen(),
    ),
    const AccountTab(),
  ];

  static List<({IconData icon, IconData selected, String label})>
  _destinations() => [
    (
      icon: Icons.home_outlined,
      selected: Icons.home_rounded,
      label: 'space.nav.home'.tr(),
    ),
    (
      icon: Icons.schedule_outlined,
      selected: Icons.schedule,
      label: 'space.nav.routines'.tr(),
    ),
    (
      icon: Icons.grid_view_outlined,
      selected: Icons.grid_view_rounded,
      label: 'space.nav.pictograms'.tr(),
    ),
    (
      icon: Icons.insights_outlined,
      selected: Icons.insights,
      label: 'space.nav.progress'.tr(),
    ),
    (
      icon: Icons.person_outline,
      selected: Icons.person,
      label: 'space.nav.account'.tr(),
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(parentTabProvider);
    final destinations = _destinations();

    void select(int index) {
      final next = ParentTab.values[index];
      // Revenir à l'accueil relit l'avancement de la routine du jour.
      if (next == ParentTab.home) ref.invalidate(routineStepsDoneProvider);
      ref.read(parentTabProvider.notifier).show(next);
    }

    final body = IndexedStack(index: tab.index, children: _tabs);

    return GuidedTourHost(
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= railBreakpoint) {
            return Scaffold(
              body: Row(
                children: [
                  NavigationRail(
                    selectedIndex: tab.index,
                    onDestinationSelected: select,
                    labelType: NavigationRailLabelType.all,
                    groupAlignment: -0.9,
                    destinations: [
                      for (final d in destinations)
                        NavigationRailDestination(
                          icon: _tourIcon(destinations, d, d.icon),
                          selectedIcon: _tourIcon(destinations, d, d.selected),
                          label: Text(d.label),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1, color: ParentColors.border),
                  Expanded(child: body),
                ],
              ),
            );
          }
          return Scaffold(
            body: body,
            bottomNavigationBar: DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: ParentColors.border)),
              ),
              child: NavigationBar(
                selectedIndex: tab.index,
                onDestinationSelected: select,
                destinations: [
                  for (final d in destinations)
                    NavigationDestination(
                      icon: _tourIcon(destinations, d, d.icon),
                      selectedIcon: _tourIcon(destinations, d, d.selected),
                      label: d.label,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// L'icône d'un onglet, étape de la visite guidée (même ordre que la
  /// barre : Accueil, Routines, Pictos, Progrès, Compte).
  static Widget _tourIcon(
    List<({IconData icon, IconData selected, String label})> destinations,
    ({IconData icon, IconData selected, String label}) destination,
    IconData icon,
  ) {
    return TourTarget(
      step: TourStep.values[destinations.indexOf(destination)],
      child: Icon(icon),
    );
  }
}
