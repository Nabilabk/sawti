import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../emergency/my_card_button.dart';
import '../parent/lock/parent_lock_button.dart';
import 'access_control.dart';

/// « C'est fini pour aujourd'hui » : ouvert en douceur quand le temps d'un
/// espace (ou de toute l'app) est écoulé. Espace seul : l'enfant revient à
/// l'accueil et choisit autre chose. Toute l'app : seul le parent (PIN)
/// peut continuer ; le coin calme reste accessible (bouton nuage).
class TimeUpScreen extends ConsumerStatefulWidget {
  const TimeUpScreen({super.key});

  @override
  ConsumerState<TimeUpScreen> createState() => _TimeUpScreenState();
}

class _TimeUpScreenState extends ConsumerState<TimeUpScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref
          .read(ttsServiceProvider)
          .speak('space.access.time_up'.tr(), context.locale.languageCode);
    });
  }

  @override
  Widget build(BuildContext context) {
    final appDone = ref.watch(appTimeUpProvider);
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          actions: [
            const MyCardButton(),
            ParentLockButton(
              color: theme.colorScheme.onSurface,
              onUnlocked: () => context.go(AppRoutes.parent),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        Icons.bedtime_rounded,
                        size: 120,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'space.access.time_up'.tr(),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      appDone
                          ? 'space.access.see_you_tomorrow'.tr()
                          : 'space.access.choose_other'.tr(),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                    if (!appDone) ...[
                      const SizedBox(height: 32),
                      BigButton(
                        label: 'space.access.back_home'.tr(),
                        icon: Icons.home_rounded,
                        onPressed: () => context.go(AppRoutes.home),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
