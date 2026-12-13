import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/widgets/app_logo.dart';
import '../../core/widgets/logo_shapes.dart';
import '../settings/settings_provider.dart';

/// Écran de démarrage animé : il prend le relais de l'écran de démarrage
/// natif (le même logo, fixe) au lancement de l'app. L'enfant du logo fait
/// coucou une fois, le nom « Sawti » apparaît, puis l'écran s'efface en
/// fondu sur le premier écran de l'app, qui se charge derrière.
///
/// - Une seule fois, au lancement (pas au retour dans l'app).
/// - Un toucher le passe tout de suite.
/// - Animations coupées (parent ou téléphone) : pas d'écran animé, l'app
///   s'ouvre directement après l'écran natif.
/// - Mêmes couleurs que l'écran natif : celles du thème du téléphone.
class StartupSplash extends ConsumerStatefulWidget {
  const StartupSplash({super.key, required this.child});

  final Widget child;

  /// Durée totale : un cycle de l'animation du logo.
  static const Duration duration = Duration(milliseconds: logoPeriodMs);

  /// Durée du fondu de sortie.
  static const Duration fade = Duration(milliseconds: 350);

  /// Fonds de l'écran natif (pubspec.yaml, flutter_native_splash).
  static const Color lightBackground = AppTheme.background;
  static const Color darkBackground = Color(0xFF1B2430);

  @override
  ConsumerState<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends ConsumerState<StartupSplash> {
  bool? _show;
  bool _leaving = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Décidé une seule fois, au premier affichage.
    if (_show != null) return;
    var animations = !MediaQuery.disableAnimationsOf(context);
    try {
      animations =
          animations &&
          ref.read(settingsProvider.select((s) => s.animationsActives));
    } on Object {
      // Réglages absents : on suit le téléphone.
    }
    _show = animations;
    if (animations) _timer = Timer(StartupSplash.duration, _leave);
  }

  void _leave() {
    _timer?.cancel();
    if (!mounted || _leaving) return;
    setState(() => _leaving = true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_show != true) return widget.child;
    final brightness = MediaQuery.platformBrightnessOf(context);
    final dark = brightness == Brightness.dark;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: AnimatedOpacity(
            opacity: _leaving ? 0 : 1,
            duration: StartupSplash.fade,
            onEnd: () {
              if (_leaving && mounted) setState(() => _show = false);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _leave,
              child: ColoredBox(
                color: dark
                    ? StartupSplash.darkBackground
                    : StartupSplash.lightBackground,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppLogo(size: 180, plays: 1, brightness: brightness),
                      const SizedBox(height: 16),
                      // Le nom apparaît doucement sous le logo.
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOut,
                        builder: (context, value, child) => Opacity(
                          opacity: value,
                          child: Transform.translate(
                            offset: Offset(0, 12 * (1 - value)),
                            child: child,
                          ),
                        ),
                        child: Text(
                          'common.appName'.tr(),
                          style: TextStyle(
                            fontFamily: AppTheme.childFont,
                            fontWeight: FontWeight.w700,
                            fontSize: 40,
                            height: 1,
                            decoration: TextDecoration.none,
                            color: dark ? Colors.white : AppTheme.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
