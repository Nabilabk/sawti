import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../data/models/counting_profile.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/seed/base_pictograms.dart';
import '../games/game_strings.dart';
import '../settings/settings_provider.dart';

/// Plus grand nombre de l'espace « Compter ».
const int countingMax = 20;

/// Plus grand nombre demandé à chaque niveau : 1 → 5, 2 → 10, 3 → 20.
int countingMaxForLevel(int level) => switch (level) {
  <= 1 => 5,
  2 => 10,
  _ => countingMax,
};

const String _easternDigits = '٠١٢٣٤٥٦٧٨٩';

/// [number] en chiffres occidentaux (12) ou arabes orientaux (١٢).
String formatNumber(int number, {bool eastern = false}) {
  final text = '$number';
  if (!eastern) return text;
  return String.fromCharCodes(
    text.codeUnits.map((unit) => _easternDigits.codeUnitAt(unit - 48)),
  );
}

/// Le profil « Compter » de l'enfant actif (réglages du parent et séries).
final countingProfileProvider = Provider<CountingProfile>((ref) {
  return ref.watch(selectedChildProvider.select((child) => child?.counting)) ??
      const CountingProfile();
});

/// Ce que l'enfant compte : un objet dessiné ou l'un de ses pictogrammes.
class CountItem {
  const CountItem.drawn(this.kind) : pictogram = null;
  const CountItem.pictogram(Pictogram this.pictogram) : kind = picto;

  /// Clé des objets qui viennent des pictogrammes de l'enfant.
  static const String picto = 'picto';

  /// `pomme`, `etoile`, `ballon` ou [picto].
  final String kind;
  final Pictogram? pictogram;

  /// Les phrases du jeu ont une clé par objet (`counting.how_many.pomme`).
  String get textKey => kind;

  /// Le mot du pictogramme dans la langue de l'enfant (vide pour un objet
  /// dessiné : il est déjà dans les phrases).
  String name(String language) {
    final p = pictogram;
    if (p == null) return '';
    return language == 'ar' ? p.labelAr : p.labelFr;
  }
}

/// Les objets choisis par le parent pour l'enfant actif. Un pictogramme
/// qui n'existe plus redevient une pomme.
final countItemProvider = Provider<CountItem>((ref) {
  final objects = ref.watch(countingProfileProvider).objects;
  if (CountingProfile.drawnObjects.contains(objects)) {
    return CountItem.drawn(objects);
  }
  final pictograms = ref.watch(pictogramsProvider).value ?? const [];
  for (final p in [...pictograms, ...basePictograms]) {
    if (p.id == objects) return CountItem.pictogram(p);
  }
  return const CountItem.drawn(CountingProfile.defaultObjects);
});

/// Les textes du jeu pour un nombre, dans la langue de l'enfant.
extension CountingStrings on GameStrings {
  /// Le nombre en toutes lettres (« quatre », « أربعة »), pour la voix.
  String numberWord(int number) => get('counting.numbers.$number');

  /// Le nombre écrit en chiffres pour l'enfant.
  String digits(int number, CountingProfile profile) =>
      formatNumber(number, eastern: profile.easternDigits && language == 'ar');
}

/// Un objet à compter. Allumé ([lit]) : il grossit doucement et un halo
/// jaune l'entoure.
class CountObjectView extends ConsumerWidget {
  const CountObjectView({
    super.key,
    required this.item,
    required this.size,
    this.lit = false,
  });

  final CountItem item;
  final double size;
  final bool lit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final pictogram = item.pictogram;
    final Widget drawing = pictogram != null
        ? Container(
            padding: EdgeInsets.all(size * 0.06),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(size * 0.18),
            ),
            child: PictogramImage(pictogram.image),
          )
        : item.kind == 'etoile'
        ? FittedBox(
            child: Icon(Icons.star_rounded, color: Colors.amber.shade600),
          )
        : CustomPaint(
            painter: item.kind == 'ballon'
                ? const _BalloonPainter()
                : const _ApplePainter(),
          );

    return AnimatedScale(
      scale: lit ? 1.15 : 1,
      duration: settings.duration(const Duration(milliseconds: 250)),
      curve: Curves.easeOutBack,
      child: AnimatedContainer(
        duration: settings.duration(const Duration(milliseconds: 250)),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: lit
              ? [
                  BoxShadow(
                    color: Colors.yellow.shade400.withValues(alpha: 0.9),
                    blurRadius: size * 0.35,
                    spreadRadius: size * 0.05,
                  ),
                ]
              : const [],
        ),
        child: drawing,
      ),
    );
  }
}

/// [count] objets bien espacés, par lignes de 5 (comme une boîte à dix
/// cases) : jamais superposés, faciles à compter. Si [onTapItem] est
/// donné, chaque objet se touche.
class ObjectGroup extends StatelessWidget {
  const ObjectGroup({
    super.key,
    required this.count,
    required this.item,
    this.lit = const {},
    this.onTapItem,
    this.perRow = 5,
  });

  final int count;
  final CountItem item;

  /// Index des objets allumés.
  final Set<int> lit;
  final ValueChanged<int>? onTapItem;
  final int perRow;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = min(count, perRow);
        final rows = (count / perRow).ceil();
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 80.0 * columns;
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 80.0 * rows;
        final cell = min(width / columns, height / rows);
        // Un quart de la case reste vide autour de l'objet.
        final size = cell * 0.74;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var row = 0; row < rows; row++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (
                      var i = row * perRow;
                      i < min(count, (row + 1) * perRow);
                      i++
                    )
                      SizedBox.square(
                        dimension: cell,
                        child: Center(child: _cell(i, size)),
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _cell(int index, double size) {
    final view = CountObjectView(
      item: item,
      size: size,
      lit: lit.contains(index),
    );
    final onTap = onTapItem;
    if (onTap == null) return view;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(index),
      child: view,
    );
  }
}

/// Une pomme rouge avec sa queue et sa feuille.
class _ApplePainter extends CustomPainter {
  const _ApplePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Path()
      ..moveTo(w * 0.5, h * 0.28)
      ..cubicTo(w * 0.2, h * 0.12, w * 0.02, h * 0.38, w * 0.1, h * 0.62)
      ..cubicTo(w * 0.18, h * 0.88, w * 0.38, h * 0.98, w * 0.5, h * 0.9)
      ..cubicTo(w * 0.62, h * 0.98, w * 0.82, h * 0.88, w * 0.9, h * 0.62)
      ..cubicTo(w * 0.98, h * 0.38, w * 0.8, h * 0.12, w * 0.5, h * 0.28)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFE0483E));
    // Reflet doux.
    canvas.drawOval(
      Rect.fromLTWH(w * 0.22, h * 0.38, w * 0.14, h * 0.2),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    canvas.drawLine(
      Offset(w * 0.5, h * 0.3),
      Offset(w * 0.54, h * 0.08),
      Paint()
        ..color = const Color(0xFF7A4E2D)
        ..strokeWidth = w * 0.06
        ..strokeCap = StrokeCap.round,
    );
    final leaf = Path()
      ..moveTo(w * 0.55, h * 0.16)
      ..quadraticBezierTo(w * 0.72, h * 0.02, w * 0.86, h * 0.12)
      ..quadraticBezierTo(w * 0.72, h * 0.26, w * 0.55, h * 0.16)
      ..close();
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF4CAF50));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Un ballon bleu avec son nœud et sa ficelle.
class _BalloonPainter extends CustomPainter {
  const _BalloonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const color = Color(0xFF4A86C5);
    canvas.drawOval(
      Rect.fromLTWH(w * 0.18, h * 0.02, w * 0.64, h * 0.72),
      Paint()..color = color,
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.3, h * 0.14, w * 0.12, h * 0.18),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );
    final knot = Path()
      ..moveTo(w * 0.5, h * 0.72)
      ..lineTo(w * 0.44, h * 0.8)
      ..lineTo(w * 0.56, h * 0.8)
      ..close();
    canvas.drawPath(knot, Paint()..color = color);
    final string = Path()
      ..moveTo(w * 0.5, h * 0.8)
      ..quadraticBezierTo(w * 0.42, h * 0.88, w * 0.5, h * 0.98);
    canvas.drawPath(
      string,
      Paint()
        ..color = const Color(0xFF8A8A8A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.025,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
