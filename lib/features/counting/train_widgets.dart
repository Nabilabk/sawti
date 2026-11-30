import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../data/child_profile.dart';
import '../../data/repositories/child_repository.dart';
import '../settings/settings_provider.dart';
import 'counting.dart';

/// Les couleurs du train des nombres.
class TrainColors {
  TrainColors._();

  static const Color violet = Color(0xFF7E5BC2);
  static const Color violetDark = Color(0xFF5B3FA8);
  static const Color violetDeep = Color(0xFF3F2A7A);
  static const Color violetLight = Color(0xFFB9A3E8);
  static const Color violetPale = Color(0xFFEDE4FA);
  static const Color sky = Color(0xFFDCEBFA);
  static const Color skyNight = Color(0xFF1F2A44);
  static const Color hill = Color(0xFFCFE8C8);
  static const Color hillDark = Color(0xFFB7DDB0);
  static const Color wheel = Color(0xFF2D3A45);
  static const Color ink = Color(0xFF2D3A45);
  static const Color star = Color(0xFFF2B233);
  static const Color cream = Color(0xFFFFF8E6);
  static const Color amber = Color(0xFFD99A00);
  static const Color amberDark = Color(0xFF6B4A00);

  /// Les wagons, l'un après l'autre : (couleur, ombre).
  static const List<(Color, Color)> wagons = [
    (Color(0xFFFFD666), Color(0xFFE3B43A)),
    (Color(0xFF8FD19E), Color(0xFF64B077)),
    (Color(0xFF8EC1EE), Color(0xFF5E9BD0)),
    (Color(0xFFF4A6C0), Color(0xFFD9809E)),
  ];
}

/// Places dans un wagon : comme une boîte à dix cases, on voit vite
/// « 5 et encore 2 ».
const int wagonSeats = 5;

/// Une animation douce qui se répète (balancement, petit saut...), arrêtée
/// si le parent a coupé les animations.
class _Looping extends ConsumerStatefulWidget {
  const _Looping({
    required this.period,
    required this.builder,
    required this.child,
  });

  final Duration period;
  final Widget Function(double t, Widget child) builder;
  final Widget child;

  @override
  ConsumerState<_Looping> createState() => _LoopingState();
}

class _LoopingState extends ConsumerState<_Looping>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animated = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    if (!animated) {
      _controller.stop();
      return widget.child;
    }
    if (!_controller.isAnimating) _controller.repeat(reverse: true);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) =>
          widget.builder(Curves.easeInOut.transform(_controller.value), child!),
      child: widget.child,
    );
  }
}

/// Se balance doucement de gauche à droite.
class Sway extends StatelessWidget {
  const Sway({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _Looping(
    period: const Duration(milliseconds: 1600),
    builder: (t, child) => Transform.rotate(
      angle: (t - 0.5) * 0.14,
      alignment: Alignment.bottomCenter,
      child: child,
    ),
    child: child,
  );
}

/// Fait de petits bonds (fête de fin de partie).
class Hop extends StatelessWidget {
  const Hop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _Looping(
    period: const Duration(milliseconds: 700),
    builder: (t, child) =>
        Transform.translate(offset: Offset(0, -10 * t), child: child),
    child: child,
  );
}

/// Avance en roulant (la locomotive tressaute un peu).
class Chug extends StatelessWidget {
  const Chug({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _Looping(
    period: const Duration(milliseconds: 500),
    builder: (t, child) =>
        Transform.translate(offset: Offset(0, -2.5 * t), child: child),
    child: child,
  );
}

/// Scintille doucement (étoiles).
class Twinkle extends StatelessWidget {
  const Twinkle({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _Looping(
    period: const Duration(milliseconds: 1200),
    builder: (t, child) => Opacity(
      opacity: 0.45 + 0.55 * t,
      child: Transform.scale(scale: 0.88 + 0.2 * t, child: child),
    ),
    child: child,
  );
}

/// La mascotte de l'enfant (son animal, sinon le chat), dans un rond
/// blanc : c'est elle qui conduit le train.
class CountingMascot extends ConsumerWidget {
  const CountingMascot({
    super.key,
    this.size = 96,
    this.borderColor = TrainColors.violetLight,
    this.hop = false,
  });

  final double size;
  final Color borderColor;

  /// Fait des bonds (fête) au lieu de se balancer.
  final bool hop;

  /// L'image de la mascotte : l'animal choisi, sinon l'avatar personnalisé
  /// (image en ligne ou en `data:`), sinon la photo de l'enfant, sinon le
  /// chat. Renvoie aussi si c'est une photo (elle remplit le rond).
  static ({String image, bool photo}) imageFor(String avatar, String photo) {
    if (isAvatar(avatar)) return (image: avatarAsset(avatar), photo: false);
    for (final custom in [avatar, photo]) {
      if (custom.startsWith('https://') || custom.startsWith('data:image')) {
        return (image: custom, photo: true);
      }
    }
    return (image: avatarAsset('chat'), photo: false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final mascot = imageFor(child?.avatar ?? '', child?.photo ?? '');
    final badge = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      padding: mascot.photo ? EdgeInsets.zero : EdgeInsets.all(size * 0.12),
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: max(3, size * 0.04)),
        boxShadow: [
          BoxShadow(
            color: TrainColors.violet.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: mascot.photo
          ? PictogramImage(mascot.image, fit: BoxFit.cover)
          : Image.asset(assetImagePath(mascot.image), fit: BoxFit.contain),
    );
    return ExcludeSemantics(
      child: hop ? Hop(child: badge) : Sway(child: badge),
    );
  }
}

/// La bulle où parle la mascotte.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    super.key,
    required this.title,
    this.subtitle,
    this.textDirection,
  });

  final String title;
  final String? subtitle;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = this.subtitle;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadiusDirectional.only(
          topStart: Radius.circular(22),
          topEnd: Radius.circular(22),
          bottomEnd: Radius.circular(22),
          bottomStart: Radius.circular(6),
        ),
        boxShadow: [
          BoxShadow(
            color: TrainColors.ink.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            textDirection: textDirection,
            style: theme.textTheme.titleLarge?.copyWith(
              color: TrainColors.ink,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
          if (subtitle != null)
            Text(
              subtitle,
              textDirection: textDirection,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: const Color(0xFF4E5B66),
              ),
            ),
        ],
      ),
    );
  }
}

/// Le ciel, quelques nuages et les collines derrière l'espace « Compter ».
/// Nuit douce en mode sombre.
class TrainSky extends StatelessWidget {
  const TrainSky({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _SkyPainter(dark: dark),
      size: Size.infinite,
    );
  }
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = dark ? TrainColors.skyNight : TrainColors.sky,
    );
    final cloud = Paint()
      ..color = Colors.white.withValues(alpha: dark ? 0.12 : 0.85);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.78, 60), width: 80, height: 28),
      cloud,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.84, 50), width: 50, height: 26),
      cloud,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w * 0.18, 130), width: 64, height: 22),
      cloud,
    );
    final back = Path()
      ..moveTo(0, h - 40)
      ..quadraticBezierTo(w * 0.25, h - 74, w * 0.5, h - 48)
      ..quadraticBezierTo(w * 0.75, h - 24, w, h - 58)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = dark ? const Color(0xFF2E4A3A) : TrainColors.hill,
    );
    final front = Path()
      ..moveTo(0, h - 18)
      ..quadraticBezierTo(w * 0.35, h - 44, w * 0.65, h - 22)
      ..quadraticBezierTo(w * 0.85, h - 8, w, h - 26)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      front,
      Paint()..color = dark ? const Color(0xFF26402F) : TrainColors.hillDark,
    );
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.dark != dark;
}

/// La locomotive. Avec [label], elle porte le nombre sur une grande
/// plaque blanche (écran « Découvrir ») ; sans, c'est une petite
/// locomotive en tête de train.
class Locomotive extends StatelessWidget {
  const Locomotive({super.key, required this.width, this.label});

  final double width;
  final Widget? label;

  @override
  Widget build(BuildContext context) {
    final height = width * 0.82;
    final label = this.label;
    return Chug(
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _LocomotivePainter())),
            if (label != null)
              Positioned(
                left: width * 0.13,
                top: height * 0.28,
                width: width * 0.5,
                height: height * 0.47,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(width * 0.09),
                  ),
                  alignment: Alignment.center,
                  padding: EdgeInsets.all(width * 0.02),
                  child: FittedBox(child: label),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LocomotivePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final violet = Paint()..color = TrainColors.violet;
    final dark = Paint()..color = TrainColors.violetDark;
    final deep = Paint()..color = TrainColors.violetDeep;
    final light = Paint()..color = TrainColors.violetLight;
    final wheel = Paint()..color = TrainColors.wheel;
    // Cheminée.
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.65,
        h * 0.07,
        w * 0.78,
        h * 0.3,
        Radius.circular(w * 0.03),
      ),
      dark,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.62,
        h * 0.04,
        w * 0.81,
        h * 0.11,
        Radius.circular(w * 0.03),
      ),
      deep,
    );
    // Corps et cabine.
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.06,
        h * 0.23,
        w * 0.93,
        h * 0.82,
        Radius.circular(w * 0.11),
      ),
      violet,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.7,
        h * 0.32,
        w * 0.89,
        h * 0.53,
        Radius.circular(w * 0.04),
      ),
      light,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.03,
        h * 0.72,
        w * 0.97,
        h * 0.8,
        Radius.circular(w * 0.03),
      ),
      dark,
    );
    // Roues.
    for (final (x, r) in [(0.23, 0.095), (0.56, 0.095), (0.84, 0.07)]) {
      canvas.drawCircle(Offset(w * x, h * 0.85), w * r, wheel);
      canvas.drawCircle(Offset(w * x, h * 0.85), w * r * 0.36, light);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Un wagon de [wagonSeats] places, avec ses roues.
class Wagon extends StatelessWidget {
  const Wagon({
    super.key,
    required this.seats,
    required this.seatSize,
    this.colors = const (Color(0xFFFFD666), Color(0xFFE3B43A)),
  });

  /// Une case par place : l'objet, ou `null` pour une place vide.
  final List<Widget?> seats;
  final double seatSize;
  final (Color, Color) colors;

  @override
  Widget build(BuildContext context) {
    final (color, shadow) = colors;
    final gap = seatSize * 0.18;
    final width = seatSize * wagonSeats + gap * (wagonSeats + 1);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width,
          padding: EdgeInsets.symmetric(
            horizontal: gap / 2,
            vertical: seatSize * 0.16,
          ),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(seatSize * 0.36),
            boxShadow: [BoxShadow(color: shadow, offset: const Offset(0, 4))],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final seat in seats)
                SizedBox.square(
                  dimension: seatSize,
                  child:
                      seat ??
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                      ),
                ),
            ],
          ),
        ),
        SizedBox(
          width: width,
          height: seatSize * 0.42,
          child: CustomPaint(painter: _WheelsPainter()),
        ),
      ],
    );
  }
}

class _WheelsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height * 0.5;
    final paint = Paint()..color = TrainColors.wheel;
    canvas.drawCircle(Offset(size.width * 0.18, r * 0.9), r * 0.85, paint);
    canvas.drawCircle(Offset(size.width * 0.82, r * 0.9), r * 0.85, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// [count] objets rangés dans des wagons de 5 places, les uns sous les
/// autres, avec une petite locomotive en tête si [locomotive]. Les objets
/// de [lit] sont allumés et portent leur numéro de comptage ([numbers]).
/// Si [onTapItem] est donné, chaque objet se touche.
class ObjectTrain extends StatelessWidget {
  const ObjectTrain({
    super.key,
    required this.count,
    required this.item,
    this.lit = const {},
    this.numbers = const {},
    this.onTapItem,
    this.locomotive = false,
  });

  final int count;
  final CountItem item;
  final Set<int> lit;

  /// Index de l'objet → numéro affiché (ordre dans lequel il a été compté).
  final Map<int, String> numbers;
  final ValueChanged<int>? onTapItem;
  final bool locomotive;

  @override
  Widget build(BuildContext context) {
    final wagons = max(1, (count / wagonSeats).ceil());
    return LayoutBuilder(
      builder: (context, constraints) {
        // Largeur d'un wagon = 5 places + 6 espaces (0,18 place chacun).
        const seatsPerWidth = wagonSeats + 0.18 * (wagonSeats + 1);
        final locoShare = locomotive ? 0.32 : 0.0;
        final maxWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 360.0;
        final maxHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 120.0 * wagons;
        final byWidth = maxWidth * (1 - locoShare) / seatsPerWidth;
        // Hauteur d'un wagon ≈ 1,32 place + roues 0,42 + espace 0,2.
        final byHeight = maxHeight / (wagons * 1.94);
        final seat = min(byWidth, byHeight).clamp(14.0, 72.0);

        Widget wagon(int index) {
          return Wagon(
            seatSize: seat,
            colors: TrainColors.wagons[index % TrainColors.wagons.length],
            seats: [
              for (var s = 0; s < wagonSeats; s++)
                if (index * wagonSeats + s < count)
                  _seat(index * wagonSeats + s, seat)
                else
                  null,
            ],
          );
        }

        final rows = [
          for (var i = 0; i < wagons; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : seat * 0.2),
              child: i == 0 && locomotive
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        wagon(i),
                        SizedBox(width: seat * 0.12),
                        Locomotive(width: seat * 2.2),
                      ],
                    )
                  : wagon(i),
            ),
        ];
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: rows,
            ),
          ),
        );
      },
    );
  }

  Widget _seat(int index, double size) {
    final isLit = lit.contains(index);
    final number = numbers[index];
    Widget view = CountObjectView(item: item, size: size * 0.86, lit: isLit);
    if (number != null) {
      view = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          view,
          PositionedDirectional(
            top: -size * 0.16,
            end: -size * 0.12,
            child: Container(
              width: size * 0.44,
              height: size * 0.44,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: TrainColors.violetDark,
                shape: BoxShape.circle,
              ),
              child: FittedBox(
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Text(
                    number,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    final onTap = onTapItem;
    if (onTap == null) return Center(child: view);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(index),
      child: Center(child: view),
    );
  }
}

/// La barre de progression d'un jeu : un rail où avance une petite
/// locomotive.
class RailProgress extends ConsumerWidget {
  const RailProgress({super.key, required this.progress});

  /// De 0 à 1.
  final double progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        const loco = 36.0;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: progress.clamp(0.0, 1.0)),
          duration: settings.duration(const Duration(milliseconds: 600)),
          curve: Curves.easeOut,
          builder: (context, value, _) {
            final x = (constraints.maxWidth - loco) * value;
            return SizedBox(
              height: 40,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _RailPainter(value)),
                  ),
                  PositionedDirectional(
                    start: x,
                    top: 0,
                    child: Locomotive(width: loco),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rail = Paint()..color = const Color(0xFFE7D9B4);
    final done = Paint()..color = TrainColors.amber;
    for (final y in [size.height - 10, size.height - 3]) {
      canvas.drawRRect(
        RRect.fromLTRBR(0, y, size.width, y + 4, const Radius.circular(2)),
        rail,
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          0,
          y,
          size.width * progress,
          y + 4,
          const Radius.circular(2),
        ),
        done,
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) => old.progress != progress;
}

/// Fin de partie : le train arrive en gare et la mascotte fait la fête.
class TrainArrival extends StatelessWidget {
  const TrainArrival({super.key, this.height = 200});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          return Stack(
            children: [
              Positioned.fill(child: CustomPaint(painter: _StationPainter())),
              Positioned(
                left: w * 0.4,
                top: height * 0.04,
                child: CountingMascot(
                  size: height * 0.34,
                  borderColor: TrainColors.star,
                  hop: true,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.55)
        ..quadraticBezierTo(w * 0.3, h * 0.42, w * 0.55, h * 0.52)
        ..quadraticBezierTo(w * 0.8, h * 0.6, w, h * 0.5)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = TrainColors.hill,
    );
    final rail = Paint()..color = const Color(0xFF9AB3C9);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.86, w, 4), rail);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.9, w, 4), rail);
    // La gare.
    final sx = w * 0.66;
    canvas.drawRRect(
      RRect.fromLTRBR(
        sx,
        h * 0.3,
        sx + w * 0.28,
        h * 0.72,
        const Radius.circular(10),
      ),
      Paint()..color = Colors.white,
    );
    canvas.drawPath(
      Path()
        ..moveTo(sx - w * 0.03, h * 0.32)
        ..lineTo(sx + w * 0.14, h * 0.12)
        ..lineTo(sx + w * 0.31, h * 0.32)
        ..close(),
      Paint()..color = const Color(0xFFE0483E),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        sx + w * 0.1,
        h * 0.5,
        sx + w * 0.18,
        h * 0.72,
        const Radius.circular(6),
      ),
      Paint()..color = TrainColors.violetLight,
    );
    // Le train.
    final y = h * 0.6;
    final car = h * 0.2;
    for (final (x, color) in [
      (0.05, TrainColors.wagons[0].$1),
      (0.22, TrainColors.wagons[1].$1),
    ]) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          w * x,
          y,
          w * x + w * 0.15,
          y + car,
          const Radius.circular(10),
        ),
        Paint()..color = color,
      );
    }
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.39,
        y - car * 0.6,
        w * 0.6,
        y + car,
        const Radius.circular(16),
      ),
      Paint()..color = TrainColors.violet,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(
        w * 0.5,
        y - car * 1.1,
        w * 0.55,
        y - car * 0.4,
        const Radius.circular(4),
      ),
      Paint()..color = TrainColors.violetDark,
    );
    final wheel = Paint()..color = TrainColors.wheel;
    for (final x in [0.09, 0.16, 0.26, 0.33, 0.44, 0.55]) {
      canvas.drawCircle(Offset(w * x, y + car + 4), car * 0.22, wheel);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
