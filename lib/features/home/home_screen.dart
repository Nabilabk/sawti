import 'dart:math' show min, pi, sin;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/language_sync.dart';
import '../../core/scanning.dart';
import '../../core/time_of_day.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/pop_on_tap.dart';
import '../../data/child_profile.dart';
import '../../data/models/child.dart';
import '../../data/models/home_layout.dart';
import '../../data/repositories/child_repository.dart';
import '../emergency/my_card_button.dart';
import '../mood/mood_checkin_screen.dart';
import '../parent/lock/parent_lock_button.dart';
import '../profile/who_are_you_screen.dart';
import '../settings/settings_provider.dart';
import 'access_control.dart';
import 'home_cards.dart';

/// Accueil enfant : un paysage doux, la mascotte de l'enfant, de
/// grandes cartes colorées et un petit bouton parent.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = context.locale.languageCode;
    final locked = ref.watch(settingsProvider.select((s) => s.modeVerrouille));
    final shared = ref.watch(settingsProvider.select((s) => s.appareilPartage));

    // Les cartes choisies par le parent (« Accueil de l'enfant »), dans son
    // ordre. ref.watch : un changement du parent s'applique aussitôt.
    final layout =
        ref.watch(selectedChildProvider)?.homeLayout ?? const HomeLayout();

    // Contrôle parental : une carte fermée (horaire, temps limite, routine
    // pas finie) est grisée ; la toucher explique pourquoi, doucement.
    // Temps avant la fermeture de chaque espace (sa plage horaire ou son
    // temps limite), écrit sous sa carte. usageProvider change chaque
    // seconde : le compte à rebours avance tout seul.
    final usage = ref.watch(usageProvider);
    final cardRulesOnly = layout.withAppLimit(null);

    final cards = [
      for (final card in layout.visible)
        _HomeCard(
          remaining: remainingSeconds(cardRulesOnly, usage, card),
          label: homeCardInfo(card).labelKey.tr(),
          icon: homeCardInfo(card).icon,
          colors: homeCardColors(card),
          access: ref.watch(cardAccessProvider(card)),
          onTap: () {
            final access = ref.read(cardAccessProvider(card));
            if (access.block == AccessBlock.none) {
              context.go(homeCardInfo(card).route);
            } else {
              _explainBlocked(
                context,
                ref,
                blockedMessage(homeCardInfo(card).labelKey.tr(), access),
              );
            }
          },
        ),
    ];

    // Mode verrouillé : le bouton retour du téléphone ne quitte pas l'app.
    return PopScope(
      canPop: !locked,
      child: Scaffold(
        key: ValueKey(language),
        body: Stack(
          children: [
            const Positioned.fill(child: _HomeBackground()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        // Telephone : la salutation passe sous la ligne du haut,
                        // sinon elle est coupee (« Bon... »).
                        final narrow = constraints.maxWidth < 560;
                        final actions = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Appareil partagé : appui long 3 s pour revenir
                            // à « Qui es-tu ? ».
                            // Balayage : ces boutons restent touchables
                            // (appui long d'un adulte).
                            if (shared)
                              const ScanExempt(child: SwitchChildButton()),
                            const MyCardButton(),
                            const _StarButton(),
                            ScanExempt(
                              child: ParentLockButton(
                                color: Theme.of(context).colorScheme.onSurface,
                                onUnlocked: () => context.go(AppRoutes.parent),
                              ),
                            ),
                          ],
                        );
                        if (!narrow) {
                          return Row(
                            children: [
                              const _ChildLanguageButton(),
                              const SizedBox(width: 8),
                              const Expanded(child: Center(child: _Greeting())),
                              actions,
                            ],
                          );
                        }
                        return Column(
                          children: [
                            Row(
                              children: [
                                const _ChildLanguageButton(),
                                const Spacer(),
                                actions,
                              ],
                            ),
                            const SizedBox(height: 8),
                            const _Greeting(),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: OrientationBuilder(
                        builder: (context, orientation) {
                          final isPortrait =
                              orientation == Orientation.portrait;
                          // Nombre choisi par le parent, sinon automatique :
                          // 2 par ligne debout, 4 couché.
                          final perRow = layout.perRow != 0
                              ? layout.perRow
                              : (isPortrait ? 2 : 4);
                          return Column(
                            children: [
                              for (
                                var row = 0;
                                row < cards.length;
                                row += perRow
                              ) ...[
                                if (row > 0) const SizedBox(height: 16),
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (
                                        var i = row;
                                        i < min(row + perRow, cards.length);
                                        i++
                                      ) ...[
                                        if (i > row) const SizedBox(width: 16),
                                        Expanded(child: cards[i]),
                                      ],
                                    ],
                                  ),
                                ),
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
          ],
        ),
      ),
    );
  }
}

/// Une carte fermée a été touchée : la voix dit pourquoi (« Jeux ouvre à
/// 16:00 ») et un petit message l'écrit.
void _explainBlocked(BuildContext context, WidgetRef ref, String message) {
  final child = ref.read(selectedChildProvider);
  ref
      .read(ttsServiceProvider)
      .speak(message, child?.language ?? context.locale.languageCode);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Une grande carte colorée : un rond blanc avec l'icône, et le mot.
/// Mode sombre et contraste élevé : la couleur des cartes du thème.
class _HomeCard extends ConsumerWidget {
  const _HomeCard({
    required this.label,
    required this.icon,
    required this.colors,
    required this.onTap,
    required this.access,
    this.remaining,
  });

  final String label;
  final IconData icon;
  final HomeCardColors colors;
  final VoidCallback onTap;

  /// Fermée par le contrôle parental : grisée, avec une petite icône et
  /// l'heure d'ouverture (ou « Demain », « Après ma routine »).
  final CardAccess access;

  /// Ouverte avec une limite : secondes avant sa fermeture (`null` : pas
  /// de limite). Écrit sous le nom : « ⏳ 12:30 ».
  final int? remaining;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contrast = ref.watch(
      settingsProvider.select((s) => s.contrasteEleve),
    );
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    final background = (contrast || dark)
        ? theme.cardTheme.color
        : colors.background;
    final iconColor = contrast ? theme.colorScheme.primary : colors.icon;
    final circle = dark ? colors.icon.withValues(alpha: 0.25) : Colors.white;
    final blocked = access.block != AccessBlock.none;

    return ScanTarget(
      onSelect: onTap,
      radius: 24,
      child: _card(
        background: background,
        iconColor: iconColor,
        circle: circle,
        blocked: blocked,
        theme: theme,
      ),
    );
  }

  Widget _card({
    required Color? background,
    required Color iconColor,
    required Color circle,
    required bool blocked,
    required ThemeData theme,
  }) {
    return PopOnTap(
      scale: 1.04,
      child: Card(
        color: background,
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
                  Opacity(
                    opacity: blocked ? 0.4 : 1,
                    child: Column(
                      children: [
                        Container(
                          width: 128,
                          height: 128,
                          decoration: BoxDecoration(
                            color: circle,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, size: 80, color: iconColor),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineLarge,
                        ),
                      ],
                    ),
                  ),
                  if (!blocked && remaining != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      label: spokenTimeLeft(remaining!),
                      excludeSemantics: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.hourglass_top_rounded,
                            size: 36,
                            color: iconColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatRemaining(remaining!),
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (blocked) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          blockedIcon(access.block),
                          size: 36,
                          color: theme.colorScheme.onSurface,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          blockedCaption(access),
                          style: theme.textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le paysage derrière l'accueil : ciel, nuages qui glissent lentement,
/// collines. Nuit étoilée en mode sombre ; rien en contraste élevé.
class _HomeBackground extends ConsumerStatefulWidget {
  const _HomeBackground();

  @override
  ConsumerState<_HomeBackground> createState() => _HomeBackgroundState();
}

class _HomeBackgroundState extends ConsumerState<_HomeBackground>
    with SingleTickerProviderStateMixin {
  /// Un passage complet des nuages : très lent, à peine visible.
  late final AnimationController _clouds = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  );

  @override
  void dispose() {
    _clouds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    if (settings.contrasteEleve) return const SizedBox.shrink();

    if (settings.animationsActives) {
      if (!_clouds.isAnimating) _clouds.repeat();
    } else {
      _clouds.stop();
    }

    return ExcludeSemantics(
      child: CustomPaint(
        painter: _SkyPainter(
          _clouds,
          night: Theme.of(context).brightness == Brightness.dark,
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.clouds, {required this.night}) : super(repaint: clouds);

  final Animation<double> clouds;
  final bool night;

  static const _stars = [
    Offset(0.08, 0.10),
    Offset(0.30, 0.06),
    Offset(0.55, 0.14),
    Offset(0.70, 0.05),
    Offset(0.20, 0.22),
    Offset(0.95, 0.20),
  ];

  /// Nuages : position de départ, hauteur, taille.
  static const _cloudSpecs = [
    (0.05, 0.16, 1.0),
    (0.45, 0.26, 0.7),
    (0.75, 0.09, 0.85),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // Ciel.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: night
              ? const [Color(0xFF1B2440), Color(0xFF2E3C6B)]
              : const [Color(0xFFCDEBF7), Color(0xFFF2FAFD)],
        ).createShader(rect),
    );

    // Soleil, ou lune et étoiles.
    final sky = Offset(w * 0.88, h * 0.14);
    if (night) {
      final star = Paint()..color = const Color(0xFFFFE9A3);
      for (final s in _stars) {
        canvas.drawCircle(Offset(s.dx * w, s.dy * h), 2.5, star);
      }
      final r = h * 0.045;
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addOval(Rect.fromCircle(center: sky, radius: r)),
          Path()..addOval(
            Rect.fromCircle(
              center: sky + Offset(r * 0.45, -r * 0.2),
              radius: r * 0.85,
            ),
          ),
        ),
        Paint()..color = const Color(0xFFFFD65C),
      );
    } else {
      canvas.drawCircle(
        sky,
        h * 0.05,
        Paint()..color = const Color(0xFFFFE08A),
      );
    }

    // Nuages qui glissent de gauche à droite, puis reviennent.
    final cloud = Paint()
      ..color = Colors.white.withValues(alpha: night ? 0.12 : 0.9);
    final t = clouds.value;
    for (final (x0, y, scale) in _cloudSpecs) {
      final x = ((x0 + t) % 1.3 - 0.15) * w;
      _cloud(canvas, Offset(x, y * h), h * 0.035 * scale, cloud);
    }

    // Collines.
    final back = Path()
      ..moveTo(0, h * 0.86)
      ..quadraticBezierTo(w * 0.3, h * 0.78, w * 0.6, h * 0.86)
      ..quadraticBezierTo(w * 0.85, h * 0.92, w, h * 0.84)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      back,
      Paint()
        ..color = night ? const Color(0xFF2C4A3B) : const Color(0xFFBFE3A0),
    );
    final front = Path()
      ..moveTo(0, h * 0.92)
      ..quadraticBezierTo(w * 0.5, h * 0.84, w, h * 0.93)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      front,
      Paint()
        ..color = night ? const Color(0xFF24402F) : const Color(0xFF9FD27F),
    );
  }

  void _cloud(Canvas canvas, Offset c, double s, Paint paint) {
    canvas.drawCircle(c + Offset(-s, s * 0.2), s * 0.8, paint);
    canvas.drawCircle(c, s, paint);
    canvas.drawCircle(c + Offset(s, s * 0.2), s * 0.8, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: c + Offset(0, s * 0.45),
          width: s * 3.2,
          height: s * 0.9,
        ),
        Radius.circular(s * 0.45),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.night != night;
}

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

/// L'enfant déjà salué : la salutation n'est dite qu'UNE fois par
/// ouverture de l'app et par enfant (sur un appareil partagé, chaque
/// enfant qui choisit son avatar est salué). Ce drapeau vit en dehors de
/// l'écran : reconstruire l'accueil (par exemple quand la langue change en
/// passant à l'espace parent) ne le remet pas à zéro.
String? _greetedChildId;

/// L'enfant pour qui l'écran d'humeur a déjà recouvert l'accueil depuis
/// l'ouverture de l'app. Global, comme le drapeau au-dessus.
String? _moodShownForChildId;

/// Clé de traduction de la salutation selon le moment de la journée (même
/// règle que la routine, voir time_of_day.dart). Avant 5 h, on dit
/// encore « bonsoir ».
String _greetingKey() {
  final now = DateTime.now();
  if (now.hour < 5) return 'profile.greeting_evening';
  return switch (momentOfDay(now)) {
    'matin' => 'profile.greeting_morning',
    'apres-midi' => 'profile.greeting_afternoon',
    _ => 'profile.greeting_evening',
  };
}

/// La mascotte (ou la photo) et la salutation selon l'heure (« Bonjour /
/// Bon après-midi / Bonsoir + prénom »), dite à voix haute UNE fois par
/// ouverture de l'app, dans la langue de l'enfant, jamais dans l'espace
/// parent. La mascotte se balance doucement et fait un petit bond en
/// saluant. Animations coupées : elle reste immobile.
class _Greeting extends ConsumerStatefulWidget {
  const _Greeting();

  @override
  ConsumerState<_Greeting> createState() => _GreetingState();
}

class _GreetingState extends ConsumerState<_Greeting>
    with TickerProviderStateMixin {
  late final AnimationController _sway = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
    value: 0.5,
  );
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void dispose() {
    _sway.dispose();
    _hop.dispose();
    super.dispose();
  }

  void _speakOnce(Child child) {
    if (_greetedChildId == child.id) return;

    // L'accueil est recouvert (écran d'humeur, espace parent…) : on ne
    // salue pas, mais on retient qu'il a été recouvert. ModalRoute.of fait
    // reconstruire ce widget quand l'accueil redevient visible.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      // Seul l'ecran d'humeur compte (pas la connexion, un dialogue,
      // l'espace parent...) : sinon on saluerait avant lui.
      if (GoRouter.of(context).state.uri.path.startsWith(AppRoutes.mood)) {
        _moodShownForChildId = child.id;
      }
      return;
    }

    // L'écran « Comment je me sens ? » va s'ouvrir (même règle que
    // MoodCheckInHost) : on attend qu'il soit passé, pour saluer en
    // arrivant sur l'accueil, dans les deux langues.
    final moodComing =
        _moodShownForChildId != child.id &&
        ref.read(settingsProvider).checkinHumeur &&
        MoodCheckIn.isDue(ref.read(sharedPreferencesProvider), child.id);
    if (moodComing) return;

    // Jamais dans une autre langue que celle de l'enfant. On regarde la
    // langue dont les textes sont VRAIMENT chargés (Localizations), et non
    // context.locale : au démarrage, context.locale change une fraction de
    // seconde avant que les textes soient prêts.
    if (Localizations.localeOf(context).languageCode != child.language) {
      return;
    }

    _greetedChildId = child.id;
    // Le texte est fabriqué maintenant, quand la bonne langue est prête.
    final text = _greetingKey().tr(args: [child.firstName]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(ttsServiceProvider).speak(text, child.language);
      if (ref.read(settingsProvider).animationsActives) {
        _hop.forward(from: 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    if (child == null) return const SizedBox.shrink();
    _speakOnce(child);

    final animations = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    if (animations) {
      if (!_sway.isAnimating) _sway.repeat(reverse: true);
    } else {
      _sway.stop();
    }

    final Widget avatar = isAvatar(child.avatar)
        ? AnimatedBuilder(
            animation: Listenable.merge([_sway, _hop]),
            builder: (context, badge) => Transform.translate(
              offset: Offset(0, animations ? -16 * sin(pi * _hop.value) : 0),
              child: Transform.rotate(
                angle: animations
                    ? (Curves.easeInOut.transform(_sway.value) - 0.5) * 0.14
                    : 0,
                child: badge,
              ),
            ),
            child: _MascotBadge(avatar: child.avatar),
          )
        : ChildAvatar(
            firstName: child.firstName,
            photo: child.photo,
            avatar: child.avatar,
            radius: 28,
          );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        avatar,
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            _greetingKey().tr(args: [child.firstName]),
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
      ],
    );
  }
}

/// La mascotte : l'animal de l'enfant dans un rond blanc, entouré de sa
/// couleur préférée.
class _MascotBadge extends StatelessWidget {
  const _MascotBadge({required this.avatar});

  final String avatar;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76,
      height: 76,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: Theme.of(context).colorScheme.primary,
          width: 3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Image.asset(avatarAsset(avatar), fit: BoxFit.contain),
    );
  }
}
