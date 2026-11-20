import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../parent/lock/parent_lock_button.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_provider.dart';
import '../../core/language_sync.dart';
import '../../data/repositories/child_repository.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/child_avatar.dart';
import '../../data/models/child.dart';
import '../../core/widgets/pop_on_tap.dart';

/// Accueil enfant : quatre grandes cartes et un petit bouton parent.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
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
      _HomeCard(
        label: 'games.title'.tr(),
        icon: Icons.extension_rounded,
        onTap: () => context.go(AppRoutes.games),
      ),
      _HomeCard(
        label: 'stories.title'.tr(),
        icon: Icons.menu_book_rounded,
        onTap: () => context.go(AppRoutes.stories),
      ),
    ];

    // Mode verrouillé : le bouton retour du téléphone ne quitte pas l'app.
    return Consumer(
      builder: (context, ref, child) => PopScope(
        canPop: !ref.watch(settingsProvider.select((s) => s.modeVerrouille)),
        child: child!,
      ),
      child: Scaffold(
      key: ValueKey(language),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
               Row(
                children: [
                  const _ChildLanguageButton(),
                  const SizedBox(width: 8),
                  const Expanded(child: Center(child: _Greeting())),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _StarButton(),
                      ParentLockButton(
                        color: AppTheme.text,
                        onUnlocked: () => context.go(AppRoutes.parent),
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
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox(width: 24, height: 24),
                          Expanded(child: cards[i]),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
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
    return PopOnTap(
      scale: 1.04,
      child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          // Quatre cartes : sur un petit écran, le contenu rétrécit au
          // lieu de déborder.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 96,
                  color: Theme.of(context).colorScheme.primary,
                ),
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
      ),
    ));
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
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: IconButton(
        tooltip: 'rewards.title'.tr(),
        icon: const Icon(Icons.star_rounded),
        color: Colors.amber,
        onPressed: () => context.go(AppRoutes.stars),
      ),
    );
  }
}

/// Langue de l'espace enfant : c'est celle du profil de l'enfant actif.
/// La changer ici modifie son profil (et la voix des pictogrammes). Sans
/// enfant, elle change la langue du parent.
class _ChildLanguageButton extends ConsumerWidget {
  const _ChildLanguageButton();

  Future<void> _change(WidgetRef ref, String language) async {
    final child = ref.read(selectedChildProvider);
    final repository = ref.read(childRepositoryProvider);
    if (child != null && repository != null) {
      await repository.updateProfile(child.copyWith(language: language));
    } else {
      await ref.read(parentLanguageProvider.notifier).set(language);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DropdownButton<String>(
      value: context.locale.languageCode,
      underline: const SizedBox.shrink(),
      items: [
        DropdownMenuItem(value: 'fr', child: Text('common.french'.tr())),
        DropdownMenuItem(value: 'ar', child: Text('common.arabic'.tr())),
      ],
      onChanged: (language) {
        if (language != null) _change(ref, language);
      },
    );
  }
  

}
/// L'avatar et « Bonjour + prénom », dit à voix haute une fois à
/// l'arrivée sur l'accueil (et à chaque changement de langue).
class _Greeting extends ConsumerStatefulWidget {
  const _Greeting();

  @override
  ConsumerState<_Greeting> createState() => _GreetingState();
}

class _GreetingState extends ConsumerState<_Greeting> {
  bool _spoken = false;

  void _speakOnce(Child child) {
    if (_spoken) return;
    _spoken = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(ttsServiceProvider).speak(
            'profile.hello'.tr(args: [child.firstName]),
            child.language,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    if (child == null) return const SizedBox.shrink();
    _speakOnce(child);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChildAvatar(
          firstName: child.firstName,
          photo: child.photo,
          avatar: child.avatar,
          radius: 28,
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            'profile.hello'.tr(args: [child.firstName]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
      ],
    );
  }
}
