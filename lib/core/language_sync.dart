import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/repositories/child_repository.dart';
import '../features/settings/settings_provider.dart';

/// La langue choisie par le PARENT pour son espace (`fr` ou `ar`), gardée
/// sur l'appareil. `null` tant qu'elle n'a jamais été enregistrée.
class ParentLanguage extends Notifier<String?> {
  static const String _key = 'parent_language';

  @override
  String? build() => ref.read(sharedPreferencesProvider).getString(_key);

  Future<void> set(String language) async {
    state = language;
    await ref.read(sharedPreferencesProvider).setString(_key, language);
  }
}

final parentLanguageProvider = NotifierProvider<ParentLanguage, String?>(
  ParentLanguage.new,
);

/// L'espace parent (et « À propos ») est dans la langue du parent ;
/// l'espace enfant est dans la langue de l'enfant actif (son profil).
///
/// La langue change toute seule quand on passe d'un espace à l'autre, quand
/// le parent change d'enfant actif ou modifie la langue de l'enfant.
class LanguageSync extends ConsumerStatefulWidget {
  const LanguageSync({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  /// Les chemins qui ne sont pas l'espace enfant.
  static bool isParentPath(String path) =>
      path.startsWith('/parent') || path.startsWith('/about');

  @override
  ConsumerState<LanguageSync> createState() => _LanguageSyncState();
}

class _LanguageSyncState extends ConsumerState<LanguageSync> {
  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_apply);
    WidgetsBinding.instance.addPostFrameCallback((_) => _apply());
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_apply);
    super.dispose();
  }

  void _apply() {
    if (!mounted) return;
    final path = widget.router.routerDelegate.currentConfiguration.uri.path;
    // L'accueil guidé choisit lui-même la langue.
    if (path.startsWith('/onboarding')) return;

    final current = context.locale.languageCode;
    var parent = ref.read(parentLanguageProvider);
    if (parent == null) {
      // Première fois : la langue actuelle de l'app est celle du parent.
      parent = current;
      ref.read(parentLanguageProvider.notifier).set(current);
    }
    final wanted = LanguageSync.isParentPath(path)
        ? parent
        : ref.read(selectedChildProvider)?.language ?? parent;
    if (wanted != current && (wanted == 'fr' || wanted == 'ar')) {
      context.setLocale(Locale(wanted));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      selectedChildProvider.select((child) => child?.language),
      (_, _) => _apply(),
    );
    ref.listen(parentLanguageProvider, (_, _) => _apply());
    return widget.child;
  }
}
