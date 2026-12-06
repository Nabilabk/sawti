import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lottie/lottie.dart';

import '../../app/router.dart';
import '../../core/widgets/app_card.dart';
import '../settings/settings_provider.dart';

/// Coin calme : le menu des outils apaisants, avec un nuage qui flotte en
/// haut et des vagues en bas. Animations coupées : elles restent fixes.
class CalmHomeScreen extends ConsumerWidget {
  const CalmHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;
    final soundOn = ref.watch(settingsProvider.select((s) => s.sonActive));
    final animations = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );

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
            // Décor : un nuage qui flotte dans un petit ciel.
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  height: 160,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFFCDEBF7), Color(0xFFEAF6FB)],
                    ),
                  ),
                  child: Lottie.asset(
                    'assets/animations/nuage.json',
                    animate: animations,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            tile(
              Icons.thermostat,
              'calm.thermometer'.tr(),
              AppRoutes.calmThermometer,
            ),
            tile(Icons.air, 'calm.breathing'.tr(), AppRoutes.calmBreathing),
            tile(
              Icons.looks_one_outlined,
              'calm.counting'.tr(),
              AppRoutes.calmCounting,
            ),
            tile(
              Icons.hourglass_bottom_rounded,
              'calm.wait'.tr(),
              AppRoutes.calmWait,
            ),
            // Son coupé : seulement les outils visuels.
            if (soundOn)
              tile(Icons.graphic_eq, 'calm.sounds'.tr(), AppRoutes.calmSounds),
            const SizedBox(height: 8),
            // Décor : des vagues qui glissent doucement.
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: 90,
                  child: Lottie.asset(
                    'assets/animations/vagues.json',
                    animate: animations,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
