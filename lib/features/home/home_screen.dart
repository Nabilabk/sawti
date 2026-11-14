import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../parent/parent_lock_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../settings/settings_provider.dart';

/// Accueil enfant : deux grandes cartes et un petit bouton parent.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _StarButton(),
                      IconButton(
                        tooltip: 'parent.title'.tr(),
                        icon: const Icon(Icons.lock_outline_rounded),
                        color: AppTheme.text,
                        onPressed: () async {
                          if (await showParentLock(context) &&
                              context.mounted) {
                            context.go(AppRoutes.parent);
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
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
/// Petit bouton étoile : apparition douce, sans son. Animations coupées :
/// il est visible tout de suite.
class _StarButton extends ConsumerWidget {
  const _StarButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: settings.duration(const Duration(milliseconds: 600)),
      builder: (context, value, child) =>
          Opacity(opacity: value, child: child),
      child: IconButton(
        tooltip: 'rewards.title'.tr(),
        icon: const Icon(Icons.star_rounded),
        color: Colors.amber,
        onPressed: () => context.go(AppRoutes.stars),
      ),
    );
  }
}
