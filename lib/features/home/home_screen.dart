import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/widgets/child_avatar.dart';
import '../../data/models/child.dart';
import '../../data/repositories/child_repository.dart';
import '../parent/parent_lock_dialog.dart';

/// Accueil enfant : deux grandes cartes et un petit bouton parent. Si le
/// parent a plusieurs enfants, leurs photos en haut permettent de choisir
/// l'enfant actif.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final children = ref.watch(childrenProvider).value ?? const <Child>[];
    final selected = ref.watch(selectedChildProvider);

    final cards = [
      _HomeCard(
        label: 'common.communicate'.tr(),
        icon: Icons.record_voice_over_rounded,
        onTap: () => context.go(AppRoutes.communication),
      ),
      _HomeCard(
        label: 'common.myDay'.tr(),
        icon: Icons.wb_sunny_rounded,
        onTap: () => context.go(AppRoutes.schedule),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  DropdownButton<Locale>(
                    value: context.locale,
                    underline: const SizedBox.shrink(),
                    items: [
                      DropdownMenuItem(
                        value: const Locale('fr'),
                        child: Text('common.french'.tr()),
                      ),
                      DropdownMenuItem(
                        value: const Locale('ar'),
                        child: Text('common.arabic'.tr()),
                      ),
                    ],
                    onChanged: (locale) async {
                      if (locale != null) {
                        await context.setLocale(locale);
                      }
                    },
                  ),
                  IconButton(
                    tooltip: 'parent.title'.tr(),
                    icon: const Icon(Icons.lock_outline_rounded),
                    color: AppTheme.text,
                    onPressed: () async {
                      if (await showParentLock(context) && context.mounted) {
                        context.go(AppRoutes.parent);
                      }
                    },
                  ),
                ],
              ),
              if (children.length > 1) ...[
                const SizedBox(height: 8),
                _ChildSelector(
                  children: children,
                  selectedId: selected?.id,
                  onSelect: (child) => ref
                      .read(selectedChildIdProvider.notifier)
                      .select(child.id),
                ),
              ],
              const SizedBox(height: 8),
              Expanded(
                child: OrientationBuilder(
                  builder: (context, orientation) {
                    final isPortrait = orientation == Orientation.portrait;

                    return Flex(
                      direction: isPortrait ? Axis.vertical : Axis.horizontal,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: cards[0]),
                        const SizedBox(width: 24, height: 24),
                        Expanded(child: cards[1]),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les enfants du parent, en photos : toucher une photo rend l'enfant
/// actif (ses pictogrammes et ses routines s'affichent).
class _ChildSelector extends StatelessWidget {
  const _ChildSelector({
    required this.children,
    required this.selectedId,
    required this.onSelect,
  });

  final List<Child> children;
  final String? selectedId;
  final ValueChanged<Child> onSelect;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 96,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(width: 16),
        itemBuilder: (context, index) {
          final child = children[index];
          final isSelected = child.id == selectedId;
          return Semantics(
            button: true,
            selected: isSelected,
            label: 'common.chooseChild'.tr(args: [child.firstName]),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radius),
              onTap: () => onSelect(child),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? colorScheme.primary
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: ChildAvatar(
                        firstName: child.firstName,
                        photo: child.photo,
                        radius: 26,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      child.firstName,
                      style: TextStyle(
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 96, color: AppTheme.primary),
              const SizedBox(height: 16),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
