import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/app_card.dart';
import '../settings/settings_provider.dart';

/// Coin calme : le menu des outils apaisants.
class CalmHomeScreen extends ConsumerWidget {
  const CalmHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    final soundOn = ref.watch(settingsProvider.select((s) => s.sonActive));

    Widget tile(IconData icon, String label, String route) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: AppCard(
            onTap: () => context.push(route),
            padding: const EdgeInsets.all(24),
            child: Row(
              children: [
                Icon(icon, size: 56, color: primary),
                const SizedBox(width: 20),
                Expanded(child: Text(label, style: textTheme.headlineSmall)),
              ],
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text('calm.title'.tr())),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            tile(Icons.air, 'calm.breathing'.tr(), AppRoutes.calmBreathing),
            tile(Icons.looks_one_outlined, 'calm.counting'.tr(),
                AppRoutes.calmCounting),
            // Son coupé : seulement les outils visuels.
            if (soundOn)
              tile(Icons.graphic_eq, 'calm.sounds'.tr(), AppRoutes.calmSounds),
          ],
        ),
      ),
    );
  }
}