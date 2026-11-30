import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../data/child_profile.dart';
import '../../data/models/drawing.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import 'drawing_tools.dart';

/// Un élément du dessin, dans l'ordre où il a été posé (« Annuler »
/// retire le dernier). Les positions sont en fractions de la toile (0 à
/// 1) : le dessin garde sa forme si l'écran tourne.
sealed class DrawElement {
  const DrawElement();
}

/// Un trait au doigt : la liste de ses points.
class Stroke extends DrawElement {
  Stroke({required this.color, required this.width, this.eraser = false});

  final List<Offset> points = [];
  final Color color;

  /// Épaisseur, en fraction du petit côté de la toile.
  final double width;

  /// La gomme peint avec la couleur de la feuille.
  final bool eraser;
}

/// Un tampon : un pictogramme ou l'avatar de l'enfant posé sur le dessin.
class Stamp extends DrawElement {
  const Stamp({required this.image, required this.center});

  final String image;
  final Offset center;

  /// Taille, en fraction du petit côté de la toile.
  static const double size = 0.22;
}

/// Les 3 tailles de pinceau (fraction du petit côté de la toile).
const List<double> brushSizes = [0.012, 0.03, 0.06];

/// « Je dessine » : une toile blanche plein écran, 10 couleurs douces,
/// 3 pinceaux, la gomme, des tampons, « Annuler », « Tout effacer » et
/// « J'ai fini ». Aucun son, aucune animation.
class DrawScreen extends ConsumerStatefulWidget {
  const DrawScreen({super.key});

  @override
  ConsumerState<DrawScreen> createState() => _DrawScreenState();
}

class _DrawScreenState extends ConsumerState<DrawScreen> {
  final GlobalKey _paperKey = GlobalKey();
  final List<DrawElement> _elements = [];
  Color _color = drawingPalette.first.$2;
  double _size = brushSizes[1];
  bool _eraser = false;

  /// Tampon choisi, posé au prochain appui sur la toile.
  String? _stamp;
  bool _saving = false;
  Stroke? _current;

  Offset _fraction(Offset local, Size size) =>
      Offset(local.dx / size.width, local.dy / size.height);

  void _start(Offset local, Size size) {
    final stamp = _stamp;
    if (stamp != null) {
      setState(() {
        _elements.add(Stamp(image: stamp, center: _fraction(local, size)));
        _stamp = null;
      });
      return;
    }
    final stroke = Stroke(
      color: _eraser ? paperColor : _color,
      width: _size,
      eraser: _eraser,
    )..points.add(_fraction(local, size));
    setState(() {
      _current = stroke;
      _elements.add(stroke);
    });
  }

  void _move(Offset local, Size size) {
    final stroke = _current;
    if (stroke == null) return;
    setState(() => stroke.points.add(_fraction(local, size)));
  }

  void _undo() {
    if (_elements.isEmpty) return;
    setState(() {
      _elements.removeLast();
      _current = null;
    });
  }

  Future<void> _clear() async {
    if (_elements.isEmpty) return;
    final ok = await confirmWithPicture(
      context,
      icon: Icons.delete_sweep_rounded,
      semanticLabel: 'drawing.clear_confirm'.tr(),
    );
    if (ok) setState(_elements.clear);
  }

  Future<void> _pickStamp() async {
    final child = ref.read(selectedChildProvider);
    final pictograms =
        ref.read(pictogramsProvider).value ?? const <Pictogram>[];
    final avatar = child == null
        ? ''
        : isAvatar(child.avatar)
        ? avatarAsset(child.avatar)
        : child.photo;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _StampSheet(avatar: avatar, pictograms: pictograms),
    );
    if (chosen != null) setState(() => _stamp = chosen);
  }

  Future<void> _finish() async {
    if (_elements.isEmpty || _saving) return;
    final boundary =
        _paperKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    setState(() => _saving = true);
    try {
      final side = math.max(boundary.size.width, boundary.size.height);
      final image = await boundary.toImage(pixelRatio: savedImageSide / side);
      if (!mounted) return;
      final saved = await finishDrawing(
        context,
        ref,
        image: image,
        kind: Drawing.kindFree,
      );
      if (saved && mounted) context.go(AppRoutes.drawingGallery);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 700;

    final paper = LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return Semantics(
          label: _stamp != null
              ? 'drawing.place_stamp'.tr()
              : 'drawing.canvas'.tr(),
          child: GestureDetector(
            onPanStart: (d) => _start(d.localPosition, size),
            onPanUpdate: (d) => _move(d.localPosition, size),
            onPanEnd: (_) => _current = null,
            onTapUp: (d) {
              _start(d.localPosition, size);
              _current = null;
            },
            child: RepaintBoundary(
              key: _paperKey,
              child: ClipRect(
                child: DrawingLayers(elements: _elements, size: size),
              ),
            ),
          ),
        );
      },
    );

    final tools = _Toolbar(
      color: _color,
      size: _size,
      eraser: _eraser,
      stampPending: _stamp != null,
      vertical: wide,
      onColor: (c) => setState(() {
        _color = c;
        _eraser = false;
      }),
      onSize: (s) => setState(() => _size = s),
      onEraser: () => setState(() => _eraser = !_eraser),
      onStamp: _pickStamp,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('drawing.free'.tr()),
        actions: [
          IconButton(
            tooltip: 'drawing.undo'.tr(),
            iconSize: 30,
            onPressed: _elements.isEmpty ? null : _undo,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'drawing.clear'.tr(),
            iconSize: 30,
            onPressed: _elements.isEmpty ? null : _clear,
            icon: const Icon(Icons.delete_sweep_rounded),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilledButton.icon(
              onPressed: _elements.isEmpty || _saving ? null : _finish,
              icon: const Icon(Icons.check_rounded),
              label: Text('drawing.done'.tr()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Flex(
            direction: wide ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: paper,
                ),
              ),
              const SizedBox(width: 8, height: 8),
              tools,
            ],
          ),
        ),
      ),
    );
  }
}

/// Les éléments du dessin, dans l'ordre : chaque suite de traits est
/// peinte d'un coup, les tampons sont posés par-dessus ce qui est avant
/// eux et sous ce qui vient après.
class DrawingLayers extends StatelessWidget {
  const DrawingLayers({super.key, required this.elements, required this.size});

  final List<DrawElement> elements;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final short = math.min(size.width, size.height);
    final layers = <Widget>[const ColoredBox(color: paperColor)];
    var strokes = <Stroke>[];
    void flush() {
      if (strokes.isEmpty) return;
      layers.add(CustomPaint(size: size, painter: _StrokesPainter(strokes)));
      strokes = [];
    }

    for (final element in elements) {
      switch (element) {
        case Stroke():
          strokes.add(element);
        case Stamp():
          flush();
          final side = short * Stamp.size;
          layers.add(
            Positioned(
              left: element.center.dx * size.width - side / 2,
              top: element.center.dy * size.height - side / 2,
              width: side,
              height: side,
              child: ExcludeSemantics(child: PictogramImage(element.image)),
            ),
          );
      }
    }
    flush();
    return Stack(
      children: [
        for (final layer in layers)
          layer is Positioned ? layer : Positioned.fill(child: layer),
      ],
    );
  }
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter(this.strokes);

  final List<Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final short = math.min(size.width, size.height);
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.width * short
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final points = [
        for (final p in stroke.points)
          Offset(p.dx * size.width, p.dy * size.height),
      ];
      if (points.length == 1) {
        canvas.drawCircle(
          points.first,
          paint.strokeWidth / 2,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  /// Les traits sont modifiés en place pendant le tracé : toujours
  /// repeindre (la liste est petite).
  @override
  bool shouldRepaint(_StrokesPainter old) => true;
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.color,
    required this.size,
    required this.eraser,
    required this.stampPending,
    required this.vertical,
    required this.onColor,
    required this.onSize,
    required this.onEraser,
    required this.onStamp,
  });

  final Color color;
  final double size;
  final bool eraser;
  final bool stampPending;

  /// Tablette : la barre est à côté de la toile.
  final bool vertical;
  final ValueChanged<Color> onColor;
  final ValueChanged<double> onSize;
  final VoidCallback onEraser;
  final VoidCallback onStamp;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = <Widget>[
      for (final (key, c) in drawingPalette)
        ColorDot(
          color: c,
          label: 'drawing.colors.$key'.tr(),
          selected: !eraser && c == color,
          onTap: () => onColor(c),
        ),
      for (final (i, s) in brushSizes.indexed)
        ColorDot(
          color: scheme.surfaceContainerHighest,
          label: 'drawing.brush_${i + 1}'.tr(),
          selected: s == size,
          onTap: () => onSize(s),
          child: Center(
            child: Container(
              width: 8.0 + i * 9,
              height: 8.0 + i * 9,
              decoration: BoxDecoration(
                color: eraser ? scheme.onSurface : color,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ColorDot(
        color: scheme.surfaceContainerHighest,
        label: 'drawing.eraser'.tr(),
        selected: eraser,
        onTap: onEraser,
        child: Icon(Icons.auto_fix_normal_rounded, color: scheme.onSurface),
      ),
      ColorDot(
        color: scheme.surfaceContainerHighest,
        label: 'drawing.stamp'.tr(),
        selected: stampPending,
        onTap: onStamp,
        child: Icon(Icons.approval_rounded, color: scheme.onSurface),
      ),
    ];
    return SizedBox(
      width: vertical ? 132 : null,
      height: vertical ? null : 128,
      child: SingleChildScrollView(
        scrollDirection: vertical ? Axis.vertical : Axis.horizontal,
        padding: const EdgeInsets.all(4),
        child: Wrap(
          direction: vertical ? Axis.horizontal : Axis.vertical,
          spacing: 10,
          runSpacing: 10,
          children: items,
        ),
      ),
    );
  }
}

/// Choisir un tampon : l'avatar de l'enfant et ses pictogrammes.
class _StampSheet extends StatelessWidget {
  const _StampSheet({required this.avatar, required this.pictograms});

  final String avatar;
  final List<Pictogram> pictograms;

  @override
  Widget build(BuildContext context) {
    final arabic = context.locale.languageCode == 'ar';
    final items = [
      if (avatar.isNotEmpty) (avatar, 'drawing.my_avatar'.tr()),
      for (final p in pictograms) (p.image, arabic ? p.labelAr : p.labelFr),
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: GridView.extent(
          maxCrossAxisExtent: 110,
          padding: const EdgeInsets.all(16),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (final (image, label) in items)
              Semantics(
                button: true,
                label: label,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).pop(image),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ExcludeSemantics(child: PictogramImage(image)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
