import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/language_sync.dart';

import 'package:go_router/go_router.dart';
import 'package:introduction_screen/introduction_screen.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/big_button.dart';
import '../../data/repositories/child_repository.dart';
import '../parent/auth_service.dart';
import '../parent/child_form_dialog.dart';
import '../settings/settings_provider.dart';

/// Clé SharedPreferences : `true` quand l'accueil guidé a été vu.
const String onboardingDoneKey = 'onboarding_done';

/// Accueil guidé de la première ouverture : à quoi sert l'app, choix de
/// la langue, profil de l'enfant.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  Future<void> _finish(String route) async {
    await ref.read(sharedPreferencesProvider).setBool(onboardingDoneKey, true);
    if (mounted) context.go(route);
  }

  Future<void> _createChild() async {
    final repository = ref.read(childRepositoryProvider);
    if (repository == null) return;
    final result = await showChildFormDialog(context);
    if (result == null || !mounted) return;
    try {
      final id = await repository.addChild(
        firstName: result.firstName,
        age: result.age,
        language: result.language,
        photo: result.photo,
        avatar: result.avatar,
        favoriteColor: result.favoriteColor,
      );
      await ref.read(selectedChildIdProvider.notifier).select(id);
      // Le questionnaire de réglages n'est pas imposé ici : le parent le
      // trouve dans son espace (carte « Régler l'app pour … »).
      await _finish(AppRoutes.home);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('onboarding.error'.tr())));
    }
  }

  Widget _icon(IconData icon) => Center(
    child: Icon(icon, size: 120, color: Theme.of(context).colorScheme.primary),
  );

  @override
  Widget build(BuildContext context) {
    // L'accueil de presentation garde toujours le theme clair : son fond
    // clair est fixe par IntroductionScreen. En sombre, le texte serait
    // clair sur fond clair, donc illisible.
    final light = AppTheme.forSettings(
      sombre: false,
      contraste: ref.watch(settingsProvider.select((s) => s.contrasteEleve)),
    );
    final textTheme = light.textTheme;
    final loggedIn = ref.watch(authStateProvider).value != null;
    final decoration = PageDecoration(
      titleTextStyle: textTheme.headlineMedium!,
      bodyTextStyle: textTheme.bodyLarge!,
      imagePadding: const EdgeInsets.only(top: 24),
    );

    return Theme(
      data: light,
      child: Scaffold(
        body: IntroductionScreen(
          showSkipButton: true,
          skip: const Text('Passer / تخطي'),
          next: const Text('Suivant / التالي'),
          done: Text('onboarding.done'.tr()),
          onSkip: () => _finish(AppRoutes.home),
          onDone: () => _finish(AppRoutes.home),
          pages: [
            PageViewModel(
              titleWidget: Column(
                children: [
                  Text(
                    'Bienvenue sur Sawti',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'مرحبًا بك في صوتي',
                    textAlign: TextAlign.center,
                    textDirection: ui.TextDirection.rtl,
                    style: textTheme.headlineMedium,
                  ),
                ],
              ),
              bodyWidget: Column(
                children: [
                  Text(
                    "Sawti aide les enfants autistes à communiquer avec des pictogrammes, à suivre leur journée et à gagner des étoiles.",
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'يساعد صوتي الأطفال المصابين بالتوحد على التواصل بالرموز التوضيحية، ومتابعة يومهم، وربح النجوم.',
                    textAlign: TextAlign.center,
                    textDirection: ui.TextDirection.rtl,
                    style: textTheme.bodyLarge,
                  ),
                ],
              ),
              image: const Center(child: AppLogo(size: 150)),
              decoration: decoration,
            ),
            PageViewModel(
              title: 'onboarding.p2_title'.tr(),
              image: _icon(Icons.translate),
              decoration: decoration,
              bodyWidget: Column(
                children: [
                  Text('onboarding.p2_body'.tr(), style: textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: 'fr',
                        label: Text('common.french'.tr()),
                      ),
                      ButtonSegment(
                        value: 'ar',
                        label: Text('common.arabic'.tr()),
                      ),
                    ],
                    selected: {context.locale.languageCode},
                    onSelectionChanged: (selection) {
                      context.setLocale(Locale(selection.first));
                      ref
                          .read(parentLanguageProvider.notifier)
                          .set(selection.first);
                    },
                  ),
                ],
              ),
            ),
            PageViewModel(
              title: 'onboarding.p3_title'.tr(),
              image: _icon(Icons.child_care),
              decoration: decoration,
              bodyWidget: Column(
                children: [
                  Text(
                    loggedIn
                        ? 'onboarding.p3_body_logged'.tr()
                        : 'onboarding.p3_body_guest'.tr(),
                    textAlign: TextAlign.center,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  if (loggedIn)
                    BigButton(
                      label: 'onboarding.create_child'.tr(),
                      icon: Icons.add,
                      onPressed: _createChild,
                    )
                  else ...[
                    BigButton(
                      label: 'onboarding.create_account'.tr(),
                      icon: Icons.person_add_alt,
                      onPressed: () => _finish(AppRoutes.signup),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => _finish(AppRoutes.parent),
                      child: Text('onboarding.have_account'.tr()),
                    ),
                  ],
                ],
              ),
            ),
          ],
          dotsDecorator: DotsDecorator(
            activeColor: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

/// Garde son contenu en theme clair, quelle que soit l'heure : l'accueil
/// de presentation a un fond clair fixe (IntroductionScreen).
class LightThemeScope extends ConsumerWidget {
  const LightThemeScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contrast = ref.watch(
      settingsProvider.select((s) => s.contrasteEleve),
    );
    return Theme(
      data: AppTheme.forSettings(sombre: false, contraste: contrast),
      child: child,
    );
  }
}
