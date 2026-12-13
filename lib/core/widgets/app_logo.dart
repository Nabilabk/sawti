import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../features/settings/settings_provider.dart';
import 'logo_shapes.dart';

/// Le logo de Sawti : un enfant qui fait coucou et parle.
///
/// Il est animé à l'ouverture de l'écran (coucou, bouche qui parle, yeux qui
/// clignent, points de la bulle qui sautent), deux fois seulement pour ne
/// pas distraire, puis il reste au repos. Le toucher rejoue l'animation.
/// Animations coupées par le parent (ou par le téléphone) : logo fixe.
///
/// Les formes viennent de [logoShapes], générées par
/// `tool/logo/generate_logo.py` (les mêmes que les PNG et SVG du logo).
/// [withName] : le logo suivi du nom « Sawti ».
class AppLogo extends ConsumerStatefulWidget {
  const AppLogo({
    super.key,
    this.size = 72,
    this.withName = false,
    this.plays = 2,
    this.brightness,
  });

  /// Hauteur du logo.
  final double size;
  final bool withName;

  /// Nombre de fois que l'animation se joue à l'ouverture.
  final int plays;

  /// Clair ou sombre ; par défaut, celui du thème. L'écran de démarrage
  /// suit le téléphone, comme l'écran de démarrage natif.
  final Brightness? brightness;

  @override
  ConsumerState<AppLogo> createState() => _AppLogoState();
}

class _AppLogoState extends ConsumerState<AppLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: logoPeriodMs),
  );
  bool _started = false;

  /// Réglage « animations » du parent. Sans réglages chargés (tests),
  /// on suit le réglage d'accessibilité du téléphone.
  bool _animationsOn() {
    final system = !MediaQuery.disableAnimationsOf(context);
    try {
      return system &&
          ref.watch(settingsProvider.select((s) => s.animationsActives));
    } on Object {
      return system;
    }
  }

  void _play() {
    _controller
      ..reset()
      ..repeat(count: widget.plays);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animated = _animationsOn();
    if (animated && !_started) {
      _started = true;
      _play();
    } else if (!animated && _controller.isAnimating) {
      _controller
        ..stop()
        ..reset();
    }
    final dark =
        (widget.brightness ?? Theme.of(context).brightness) == Brightness.dark;
    final palette = logoPalettes[dark ? 'dark' : 'light']!;

    Widget logo = SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: LogoPainter(
            pose: animated && _controller.isAnimating
                ? LogoPose.at(_controller.value)
                : LogoPose.rest,
            palette: palette,
          ),
        ),
      ),
    );
    if (animated) {
      logo = GestureDetector(onTap: _play, child: logo);
    }

    if (widget.withName) {
      logo = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          logo,
          SizedBox(width: widget.size * 0.12),
          Text(
            'common.appName'.tr(),
            style: TextStyle(
              fontFamily: AppTheme.childFont,
              fontWeight: FontWeight.w700,
              fontSize: widget.size * 0.5,
              height: 1,
              color: dark ? Colors.white : AppTheme.text,
            ),
          ),
        ],
      );
    }

    return Semantics(
      label: 'common.appName'.tr(),
      image: true,
      child: ExcludeSemantics(child: logo),
    );
  }
}

/// La pose du logo à un instant du cycle (mêmes calculs que `pose()` dans
/// `tool/logo/generate_logo.py`).
class LogoPose {
  const LogoPose({
    required this.arm,
    required this.mouth,
    required this.eyes,
    required this.dots,
  });

  /// Le logo au repos (images fixes, animations coupées).
  static const LogoPose rest = LogoPose(
    arm: 0,
    mouth: 1,
    eyes: 1,
    dots: [0, 0, 0],
  );

  /// [t] : de 0 à 1 dans le cycle.
  factory LogoPose.at(double t) {
    final arm = 14 * math.sin(2 * math.pi * t * 2);
    final mouth = 0.45 + 0.55 * math.sin(2 * math.pi * t * 3).abs();
    var eyes = 1.0;
    if (t >= 0.78 && t <= 0.86) {
      eyes = math.min(1, 0.12 + 0.88 * (t - 0.82).abs() / 0.04);
    }
    final dots = [
      for (var i = 0; i < 3; i++)
        () {
          final phase = (t * 2 - i / 3) % 1;
          return phase < 1 / 3
              ? -logoDotJump * math.sin(math.pi * phase * 3)
              : 0.0;
        }(),
    ];
    return LogoPose(arm: arm, mouth: mouth, eyes: eyes, dots: dots);
  }

  /// Angle du bras, en degrés.
  final double arm;

  /// Ouverture de la bouche (0 à 1).
  final double mouth;

  /// Ouverture des yeux (0 à 1).
  final double eyes;

  /// Décalage vertical de chaque point de la bulle.
  final List<double> dots;
}

/// Dessine le logo dans la pose [pose], aux couleurs de [palette].
class LogoPainter extends CustomPainter {
  const LogoPainter({required this.pose, required this.palette});

  final LogoPose pose;
  final Map<String, int> palette;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / 1000;
    canvas.save();
    canvas.scale(scale);
    for (final shape in logoShapes) {
      final paint = Paint()
        ..color = Color(palette[shape.role]!)
        ..isAntiAlias = true;
      final d = shape.data;
      switch (shape.group) {
        case 'arm':
          canvas.save();
          canvas
            ..translate(logoArmPivotX, logoArmPivotY)
            ..rotate(pose.arm * math.pi / 180)
            ..translate(-logoArmPivotX, -logoArmPivotY);
          _draw(canvas, shape.kind, d, paint);
          canvas.restore();
        case 'eyes':
          canvas.save();
          canvas
            ..translate(0, logoEyesY)
            ..scale(1, pose.eyes)
            ..translate(0, -logoEyesY);
          _draw(canvas, shape.kind, d, paint);
          canvas.restore();
        case 'mouth':
          _draw(canvas, shape.kind, [
            d[0],
            d[1],
            d[2],
            d[3] * pose.mouth,
          ], paint);
        case final String group when group.startsWith('dot'):
          final dy = pose.dots[int.parse(group.substring(3)) - 1];
          _draw(canvas, shape.kind, [d[0], d[1] + dy, d[2]], paint);
        default:
          _draw(canvas, shape.kind, d, paint);
      }
    }
    canvas.restore();
  }

  void _draw(Canvas canvas, String kind, List<double> d, Paint paint) {
    switch (kind) {
      case 'circle':
        canvas.drawCircle(Offset(d[0], d[1]), d[2], paint);
      case 'ellipse':
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(d[0], d[1]),
            width: d[2] * 2,
            height: d[3] * 2,
          ),
          paint,
        );
      case 'mouth':
        // Bouche ouverte : demi-ellipse, le bord droit en haut.
        final rect = Rect.fromCenter(
          center: Offset(d[0], d[1]),
          width: d[2] * 2,
          height: d[3] * 2,
        );
        canvas.drawPath(
          Path()
            ..addArc(rect, 0, math.pi)
            ..close(),
          paint,
        );
      case 'polygon':
        final path = Path()..moveTo(d[0], d[1]);
        for (var i = 2; i < d.length; i += 2) {
          path.lineTo(d[i], d[i + 1]);
        }
        canvas.drawPath(path..close(), paint);
      case 'rect':
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(d[0], d[1]),
              width: d[2],
              height: d[3],
            ),
            Radius.circular(d[4]),
          ),
          paint,
        );
      case 'arc':
        canvas.drawArc(
          Rect.fromCircle(center: Offset(d[0], d[1]), radius: d[2]),
          d[3] * math.pi / 180,
          (d[4] - d[3]) * math.pi / 180,
          false,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = d[5]
            ..strokeCap = StrokeCap.round,
        );
      case 'capsule':
        canvas.drawLine(
          Offset(d[0], d[1]),
          Offset(d[2], d[3]),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = d[4]
            ..strokeCap = StrokeCap.round,
        );
    }
  }

  @override
  bool shouldRepaint(LogoPainter old) =>
      old.pose != pose || old.palette != palette;
}
