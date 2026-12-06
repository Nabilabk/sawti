import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/child_profile.dart';
import '../../data/models/child.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/models/sensory_settings.dart';
import '../parent/lock/parent_lock_button.dart';
import '../parent/parent_lock_dialog.dart';
import '../settings/settings_provider.dart';
import 'picture_code.dart';

/// Vrai quand un enfant a été choisi dans « Qui es-tu ? » depuis
/// l'ouverture de l'app. Le routeur n'envoie vers cet écran que tant
/// qu'il est faux (réglage « Appareil partagé »).
class ChildChosen extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final childChosenProvider = NotifierProvider<ChildChosen, bool>(
  ChildChosen.new,
);

/// « Qui es-tu ? » : sur un appareil partagé (école, centre, fratrie), les
/// avatars des enfants en grand. Un appui ouvre l'espace de cet enfant,
/// avec son thème, sa langue et son accueil (ils suivent tous l'enfant
/// actif, `selectedChildProvider`). Ses progrès, humeurs et phrases sont
/// alors enregistrés sous son nom.
class WhoAreYouScreen extends ConsumerWidget {
  const WhoAreYouScreen({super.key});

  /// Ouvre l'espace de [child]. Avec [protect], le réglage « Changer
  /// d'enfant » s'applique : code parent, ou code image de l'enfant (code
  /// parent s'il n'en a pas). Un enfant ne peut donc pas ouvrir seul
  /// l'espace d'un autre.
  Future<void> _choose(
    BuildContext context,
    WidgetRef ref,
    Child child, {
    bool protect = true,
  }) async {
    if (protect && !await _unlock(context, ref, child)) return;
    await ref.read(selectedChildIdProvider.notifier).select(child.id);
    ref.read(childChosenProvider.notifier).set(true);
    if (context.mounted) context.go(AppRoutes.home);
  }

  static Future<bool> _unlock(
    BuildContext context,
    WidgetRef ref,
    Child child,
  ) async {
    final mode = ref.read(settingsProvider).changementEnfant;
    Future<bool> parent() =>
        context.mounted ? showParentLock(context) : Future.value(false);
    switch (mode) {
      case ChangementEnfant.libre:
        return true;
      case ChangementEnfant.codeParent:
        return parent();
      case ChangementEnfant.codeImage:
        if (!ref.read(pictureCodesProvider.notifier).has(child.id)) {
          return parent();
        }
        return showChildPictureCode(context, child: child, adultUnlock: parent);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final childrenAsync = ref.watch(childrenProvider);
    final children = childrenAsync.value ?? const <Child>[];
    final textTheme = Theme.of(context).textTheme;

    // Un seul enfant : pas de choix à faire, on ouvre son espace.
    if (children.length == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          _choose(context, ref, children.single, protect: false);
        }
      });
    }

    final Widget body;
    if (childrenAsync.isLoading && children.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (children.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'profile.who_no_child'.tr(),
            textAlign: TextAlign.center,
            style: textTheme.titleLarge,
          ),
        ),
      );
    } else {
      body = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 24,
            runSpacing: 24,
            children: [
              for (final child in children)
                _ChildChoice(
                  child: child,
                  onTap: () => _choose(context, ref, child),
                ),
            ],
          ),
        ),
      );
    }

    // Pas de retour : l'enfant doit choisir qui il est.
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('profile.who_title'.tr()),
          actions: [
            ParentLockButton(
              color: Theme.of(context).colorScheme.onSurface,
              onUnlocked: () => context.go(AppRoutes.parent),
            ),
          ],
        ),
        body: body,
      ),
    );
  }
}

/// Un enfant : son avatar en grand, entouré de sa couleur, et son prénom.
class _ChildChoice extends StatelessWidget {
  const _ChildChoice({required this.child, required this.onTap});

  final Child child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
        colorFromProfile(child.favoriteColor) ?? theme.colorScheme.primary;

    return Semantics(
      button: true,
      label: child.firstName,
      excludeSemantics: true,
      child: PopOnTap(
        scale: 1.05,
        child: SizedBox(
          width: 200,
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 6),
                      ),
                      child: ChildAvatar(
                        firstName: child.firstName,
                        photo: child.photo,
                        avatar: child.avatar,
                        radius: 64,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      child.firstName,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.headlineSmall,
                    ),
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

/// Bouton discret de l'accueil (appareil partagé) : il faut le garder
/// appuyé 3 secondes pour revenir à « Qui es-tu ? ». Un cercle se remplit
/// pendant l'appui ; lâcher avant annule. Un enfant qui touche par hasard
/// ne change donc pas d'espace.
class SwitchChildButton extends StatefulWidget {
  const SwitchChildButton({super.key});

  @override
  State<SwitchChildButton> createState() => _SwitchChildButtonState();
}

class _SwitchChildButtonState extends State<SwitchChildButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hold = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..addStatusListener(_onStatus);

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _hold.value = 0;
    _openWho();
  }

  /// Retour à « Qui es-tu ? ». Plus d'enfant choisi : le prochain choix
  /// relance « Comment je me sens ? » pour le nouvel enfant.
  void _openWho() {
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(childChosenProvider.notifier).set(false);
    context.go(AppRoutes.whoAreYou);
  }

  void _cancel() {
    if (_hold.isAnimating) _hold.reverse();
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'profile.switch_child_hint'.tr(),
      child: Semantics(
        button: true,
        label: 'profile.switch_child'.tr(),
        hint: 'profile.switch_child_hint'.tr(),
        // TalkBack : un appui long ouvre directement l'écran.
        onLongPress: _openWho,
        child: Listener(
          onPointerDown: (_) => _hold.forward(from: 0),
          onPointerUp: (_) => _cancel(),
          onPointerCancel: (_) => _cancel(),
          child: SizedBox.square(
            dimension: 48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AnimatedBuilder(
                  animation: _hold,
                  builder: (context, _) => SizedBox.square(
                    dimension: 40,
                    child: CircularProgressIndicator(
                      value: _hold.value,
                      strokeWidth: 4,
                      color: scheme.primary,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                ),
                Icon(
                  Icons.switch_account_rounded,
                  color: scheme.onSurface.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
