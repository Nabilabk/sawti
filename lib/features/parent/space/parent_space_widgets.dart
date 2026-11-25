import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app/parent_theme.dart';
import '../../../core/widgets/child_avatar.dart';
import '../../../data/models/routine.dart';
import '../../../data/repositories/child_repository.dart';
import '../../../data/sync/sync_service.dart';
import '../child_actions.dart';

// ------------------------------------------------------------- navigation

/// Les onglets de l'espace parent, dans l'ordre de la barre.
enum ParentTab { home, routines, pictograms, progress, account }

/// L'onglet affiché. Les autres écrans peuvent en changer (par exemple
/// « Voir les progrès » sur l'accueil).
class ParentTabNotifier extends Notifier<ParentTab> {
  @override
  ParentTab build() => ParentTab.home;

  void show(ParentTab tab) => state = tab;
}

final parentTabProvider = NotifierProvider<ParentTabNotifier, ParentTab>(
  ParentTabNotifier.new,
);

/// Le contenu d'un onglet : une colonne qui défile, centrée et limitée en
/// largeur sur tablette.
class ParentPage extends StatelessWidget {
  const ParentPage({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: children,
          ),
        ),
      ),
    );
  }
}

/// En-tête d'un onglet : grand titre, sous-titre, et un bouton à droite.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.headlineMedium),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: ParentTheme.body(14, color: ParentColors.textMuted),
                ),
              ],
            ],
          ),
        ),
        ?action,
      ],
    );
  }
}

// ---------------------------------------------------------- enfant actif

/// La pastille de l'enfant actif (photo, prénom, âge) : la toucher ouvre
/// la liste des enfants pour en changer ou en ajouter un.
class ChildSwitcherButton extends ConsumerWidget {
  const ChildSwitcherButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    return Semantics(
      button: true,
      label: 'space.switchChild'.tr(),
      child: Material(
        color: Colors.white,
        shape: const StadiumBorder(
          side: BorderSide(color: ParentColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showChildSwitcher(context, ref),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 12, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                child == null
                    ? const CircleAvatar(
                        radius: 18,
                        backgroundColor: ParentColors.accentSoft,
                        child: Icon(Icons.add, color: ParentColors.ink),
                      )
                    : ChildAvatar(
                        firstName: child.firstName,
                        photo: child.photo,
                        avatar: child.avatar,
                        radius: 18,
                      ),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        child?.firstName ?? 'space.addChild'.tr(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ParentTheme.body(15, weight: FontWeight.w600),
                      ),
                      if (child != null)
                        Text(
                          childSubtitle(child),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ParentTheme.body(
                            12,
                            color: ParentColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: ParentColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La liste des enfants en bas de l'écran : toucher un enfant le rend
/// actif ; « Ajouter un enfant » ouvre le formulaire.
///
/// Le formulaire d'ajout s'ouvre APRÈS la fermeture de la liste, avec le
/// [context] et le [ref] de l'écran : ceux de la liste n'existent plus.
Future<void> showChildSwitcher(BuildContext context, WidgetRef ref) async {
  final wantsNewChild = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (context) => const _ChildSwitcherSheet(),
  );
  if (wantsNewChild == true && context.mounted) {
    await addChild(context, ref);
  }
}

class _ChildSwitcherSheet extends ConsumerWidget {
  const _ChildSwitcherSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childrenProvider).value ?? const [];
    final selected = ref.watch(selectedChildProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'space.switchChild'.tr(),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            for (final child in children)
              ListTile(
                leading: ChildAvatar(
                  firstName: child.firstName,
                  photo: child.photo,
                  avatar: child.avatar,
                ),
                title: Text(child.firstName),
                subtitle: Text(childSubtitle(child)),
                trailing: child.id == selected?.id
                    ? const Icon(Icons.check_circle, color: ParentColors.ink)
                    : null,
                onTap: () {
                  ref.read(selectedChildIdProvider.notifier).select(child.id);
                  Navigator.of(context).pop();
                },
              ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: ParentColors.accentSoft,
                child: Icon(Icons.add, color: ParentColors.ink),
              ),
              title: Text('space.addChild'.tr()),
              onTap: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------- synchronisation

/// « Synchronisé », « 3 en attente » ou « Hors ligne ».
class SyncStatusChip extends ConsumerWidget {
  const SyncStatusChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(connectivityProvider).value ?? true;
    final pending = ref.watch(pendingWritesProvider).value ?? 0;
    if (!online) {
      return ParentChip(
        icon: Icons.cloud_off_rounded,
        label: pending == 0
            ? 'space.offline'.tr()
            : 'space.offlinePending'.tr(args: ['$pending']),
        background: ParentColors.amberSoft,
        foreground: ParentColors.amber,
      );
    }
    if (pending > 0) {
      return ParentChip(
        icon: Icons.cloud_upload_outlined,
        label: 'space.pending'.tr(args: ['$pending']),
      );
    }
    // Tout est envoyé : une simple icône verte, pour laisser la place au
    // prénom de l'enfant.
    return Tooltip(
      message: 'space.synced'.tr(),
      child: Semantics(
        label: 'space.synced'.tr(),
        child: Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: ParentColors.greenSoft,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.cloud_done_outlined,
            size: 18,
            color: ParentColors.green,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- routines

/// Nom traduit d'un moment de la journée (`matin`, `apres-midi`, `soir`).
String momentLabel(String moment) {
  final key = 'space.moment.$moment';
  final label = key.tr();
  return label == key ? (routineMoments[moment] ?? moment) : label;
}

/// Icône et couleurs d'un moment de la journée.
({IconData icon, Color background, Color foreground}) momentStyle(
  String moment,
) {
  return switch (moment) {
    'apres-midi' => (
      icon: Icons.menu_book_outlined,
      background: ParentColors.greenSoft,
      foreground: ParentColors.green,
    ),
    'soir' => (
      icon: Icons.nightlight_outlined,
      background: ParentColors.purpleSoft,
      foreground: ParentColors.purple,
    ),
    _ => (
      icon: Icons.wb_sunny_outlined,
      background: ParentColors.amberSoft,
      foreground: ParentColors.amber,
    ),
  };
}

/// Le moment de la journée à [now] : matin avant midi, soir dès 18 h.
String momentAt(DateTime now) => now.hour < 12
    ? 'matin'
    : now.hour < 18
    ? 'apres-midi'
    : 'soir';

/// La routine à suivre maintenant (même choix que « Ma journée ») : celle
/// du moment de la journée, sinon la première.
Routine? routineForNow(List<Routine> routines, DateTime now) {
  if (routines.isEmpty) return null;
  final moment = momentAt(now);
  return routines.firstWhere(
    (routine) => routine.moment == moment,
    orElse: () => routines.first,
  );
}

/// Nombre d'étapes faites aujourd'hui dans la routine, tel que « Ma
/// journée » l'enregistre sur l'appareil.
final routineStepsDoneProvider = FutureProvider.autoDispose.family<int, String>(
  (ref, routineId) async {
    final today = DateTime.now();
    final date =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('routine_progress_${routineId}_$date') ?? 0;
  },
);

// ------------------------------------------------------------- graphique

/// Petit graphique de la semaine (accueil) : une barre par jour, celle
/// d'aujourd'hui en bleu.
class MiniWeekBars extends StatelessWidget {
  const MiniWeekBars({
    super.key,
    required this.starsPerDay,
    required this.week,
    this.height = 96,
  });

  final List<int> starsPerDay;
  final DateTime week;
  final double height;

  @override
  Widget build(BuildContext context) {
    final locale = context.locale.toString();
    final now = DateTime.now();
    final todayIndex = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(week).inDays;
    final most = math.max(1, starsPerDay.fold(0, math.max));
    // Place sous les barres pour la lettre du jour.
    final barMax = height - 30;
    final days = [
      for (var i = 0; i < 7; i++) DateTime(week.year, week.month, week.day + i),
    ];

    return Semantics(
      label: [
        for (var i = 0; i < 7; i++)
          '${DateFormat.EEEE(locale).format(days[i])} ${starsPerDay[i]}',
      ].join(', '),
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      height: starsPerDay[i] == 0
                          ? 4
                          : math.max(8, barMax * starsPerDay[i] / most),
                      decoration: BoxDecoration(
                        color: starsPerDay[i] == 0
                            ? ParentColors.border
                            : i == todayIndex
                            ? ParentColors.accent
                            : ParentColors.barMuted,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat.E(locale)
                          .format(days[i])
                          .characters
                          .first
                          .toUpperCase(),
                      style: ParentTheme.body(
                        12,
                        weight: i == todayIndex
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: i == todayIndex
                            ? ParentColors.text
                            : ParentColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
