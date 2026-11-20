import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../settings/settings_provider.dart';

/// Compte de 1 à 10 avec des moutons : à chaque chiffre, un mouton saute
/// la barrière, la nuit, avec son numéro sur la laine. Le chiffre est dit
/// doucement (si le son est actif).
class CountingScreen extends ConsumerStatefulWidget {
  const CountingScreen({super.key});

  @override
  ConsumerState<CountingScreen> createState() => _CountingScreenState();
}

class _CountingScreenState extends ConsumerState<CountingScreen>
    with SingleTickerProviderStateMixin {
  /// Durée d'un saut.
  static const _jump = Duration(milliseconds: 1200);

  /// Temps entre deux chiffres (saut compris).
  static const _step = Duration(milliseconds: 1500);

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: _jump, value: 1);

  int _n = 0;
  bool _running = false;

  /// Change à chaque démarrage ou fermeture pour arrêter le compte en cours.
  int _run = 0;

  @override
  void dispose() {
    _run++;
    _controller.dispose();
    super.dispose();
  }

  Future<void> _count() async {
    final token = ++_run;
    final language = context.locale.languageCode;
    final tts = ref.read(ttsServiceProvider);
    setState(() {
      _running = true;
      _n = 0;
    });

    for (var i = 1; i <= 10; i++) {
      if (!mounted || token != _run) return;
      setState(() => _n = i);
      tts.speak('$i', language);

      final start = DateTime.now();
      if (ref.read(settingsProvider).animationsActives) {
        await _controller.forward(from: 0);
      } else {
        // Animations coupées : le mouton est directement de l'autre côté.
        _controller.value = 1;
      }
      final rest = _step - DateTime.now().difference(start);
      if (rest > Duration.zero) await Future<void>.delayed(rest);
    }
    if (mounted && token == _run) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: Text('calm.counting'.tr())),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Semantics(
                    label: _n == 0 ? null : '$_n',
                    child: CustomPaint(
                      painter: _SheepScenePainter(
                        progress: _controller,
                        number: _n,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < 10; i++)
                    AnimatedContainer(
                      duration:
                          settings.duration(const Duration(milliseconds: 300)),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _n
                            ? primary
                            : primary.withValues(alpha: 0.15),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              BigButton(
                label: _n == 0
                    ? 'calm.count_start'.tr()
                    : 'calm.count_again'.tr(),
                icon: Icons.play_arrow,
                onPressed: _running ? null : _count,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La scène de nuit : ciel, étoiles, lune, colline, barrière, et le mouton
/// numéro [number] qui saute ([progress] : 0 = départ, 1 = arrivée).
class _SheepScenePainter extends CustomPainter {
  _SheepScenePainter({required this.progress, required this.number})
      : super(repaint: progress);

  final Animation<double> progress;
  final int number;

  /// Étoiles, en fractions de la largeur et de la hauteur.
  static const _stars = [
    Offset(0.08, 0.10),
    Offset(0.22, 0.22),
    Offset(0.35, 0.08),
    Offset(0.48, 0.20),
    Offset(0.60, 0.06),
    Offset(0.15, 0.36),
    Offset(0.42, 0.33),
    Offset(0.70, 0.26),
    Offset(0.93, 0.34),
    Offset(0.95, 0.07),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;

    // Ciel de nuit.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0D1B4C), Color(0xFF3A4E9C)],
        ).createShader(rect),
    );

    // Étoiles.
    final star = Paint()..color = const Color(0xFFFFE9A3);
    for (final s in _stars) {
      canvas.drawCircle(Offset(s.dx * w, s.dy * h), 2.5, star);
    }

    // Croissant de lune.
    final r = h * 0.09;
    final c = Offset(w * 0.82, h * 0.17);
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r)),
      Path()
        ..addOval(Rect.fromCircle(
          center: c + Offset(r * 0.45, -r * 0.2),
          radius: r * 0.85,
        )),
    );
    canvas.drawPath(moon, Paint()..color = const Color(0xFFFFD65C));

    // Colline : courbe de (0, ground) à (w, ground), sommet au milieu.
    final ground = h * 0.74;
    final top = h * 0.60;
    final hill = Path()
      ..moveTo(0, ground)
      ..quadraticBezierTo(w / 2, top, w, ground)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF8CCB5E), Color(0xFF4E9A45)],
        ).createShader(Rect.fromLTWH(0, top, w, h - top)),
    );

    // Hauteur de la colline à la position u (0 = gauche, 1 = droite).
    double hillY(double u) => ground - 2 * u * (1 - u) * (ground - top);

    // Taille du mouton, selon l'écran.
    final s = (w * 0.2).clamp(40.0, h * 0.28);

    // Barrière en bois, au sommet de la colline.
    final fenceBase = hillY(0.5);
    final fenceHeight = s * 0.55;
    final wood = Paint()
      ..color = const Color(0xFF9A6A3A)
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    final left = w / 2 - s * 0.35;
    final right = w / 2 + s * 0.35;
    for (final x in [left, w / 2, right]) {
      canvas.drawLine(
        Offset(x, fenceBase),
        Offset(x, fenceBase - fenceHeight),
        wood,
      );
    }
    for (final k in [0.85, 0.45]) {
      final y = fenceBase - fenceHeight * k;
      canvas.drawLine(Offset(left, y), Offset(right, y), wood);
    }

    if (number == 0) return;

    // Le mouton saute de gauche à droite, en arc au-dessus de la barrière.
    final t = progress.value;
    final u = 0.18 + 0.64 * t;
    final jump = fenceHeight + s * 0.35;
    final feet = Offset(u * w, hillY(u) - 4 * t * (1 - t) * jump);
    _drawSheep(canvas, feet, s);
  }

  /// Un mouton tourné vers la droite, pieds en [feet], de taille [s].
  void _drawSheep(Canvas canvas, Offset feet, double s) {
    final body = feet - Offset(0, s * 0.42);

    // Pattes.
    final leg = Paint()
      ..color = const Color(0xFF3B3B3B)
      ..strokeWidth = s * 0.07
      ..strokeCap = StrokeCap.round;
    for (final dx in [-0.25, -0.1, 0.12, 0.27]) {
      canvas.drawLine(
        body + Offset(dx * s, s * 0.15),
        Offset(body.dx + dx * s, feet.dy),
        leg,
      );
    }

    // Laine : des ronds blancs, avec un léger contour gris.
    const puffs = [
      Offset(-0.28, 0),
      Offset(-0.1, -0.13),
      Offset(0.1, -0.13),
      Offset(0.26, 0),
      Offset(-0.15, 0.1),
      Offset(0.12, 0.1),
      Offset(0, 0),
    ];
    final outline = Paint()..color = const Color(0xFFCBD3DE);
    final wool = Paint()..color = Colors.white;
    for (final p in puffs) {
      canvas.drawCircle(body + p * s, s * 0.22, outline);
    }
    for (final p in puffs) {
      canvas.drawCircle(body + p * s, s * 0.2, wool);
    }

    // Tête, oreille et œil.
    final head = body + Offset(s * 0.42, -s * 0.08);
    canvas.drawOval(
      Rect.fromCenter(
        center: head + Offset(-s * 0.08, -s * 0.08),
        width: s * 0.14,
        height: s * 0.09,
      ),
      Paint()..color = const Color(0xFFE8A9A0),
    );
    canvas.drawOval(
      Rect.fromCenter(center: head, width: s * 0.3, height: s * 0.24),
      Paint()..color = const Color(0xFFF6D5C3),
    );
    canvas.drawCircle(
      head + Offset(s * 0.05, -s * 0.03),
      s * 0.025,
      Paint()..color = const Color(0xFF2E3A46),
    );

    // Le numéro sur la laine.
    final text = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          fontSize: s * 0.32,
          fontWeight: FontWeight.w800,
          color: const Color(0xFF1F3B57),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, body - Offset(text.width / 2, text.height / 2));
  }

  @override
  bool shouldRepaint(_SheepScenePainter old) => old.number != number;
}