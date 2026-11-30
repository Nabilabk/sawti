import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/models/drawing.dart';
import 'coloring_pages.dart';
import 'drawing_elements.dart';
import 'drawing_prefs.dart';
import 'drawing_tools.dart';
import 'finish_screen.dart';
import 'stamp_sheet.dart';

/// Les 3 tailles de pinceau (fraction du petit côté de la toile).
const List<double> brushSizes = [0.012, 0.03, 0.06];

enum _Tool { brush, eraser, stamp, shape }

/// « Dessin libre » : une toile plein écran, la trousse de crayons (10
/// couleurs), 3 pinceaux, la gomme, les tampons et les
/// formes (agrandis avec le rond violet), le miroir et 3 feuilles. Le
/// dessin est gardé à chaque trait (« Continue ton dessin »). Aucun son,
/// aucune animation.
class DrawScreen extends ConsumerStatefulWidget {
  const DrawScreen({super.key, this.resume = false, this.idea});

  /// Reprendre le brouillon gardé.
  final bool resume;

  /// L'idée du jour (id d'un sujet de `coloringPages`) : son modèle est
  /// montré en haut, et elle est proposée à « C'est quoi, ton dessin ? ».
  final String? idea;

  @override
  ConsumerState<DrawScreen> createState() => _DrawScreenState();
}

class _DrawScreenState extends ConsumerState<DrawScreen> {
  final GlobalKey _paperKey = GlobalKey();
  final Stopwatch _clock = Stopwatch()..start();
  List<DrawElement> _elements = [];
  int _earlierSeconds = 0;
  Paper _paper = Paper.white;
  int _color = 5;
  int _size = 1;
  _Tool _tool = _Tool.brush;
  bool _mirror = false;

  /// Ce qui sera posé au prochain appui sur la toile.
  StampChoice? _pending;

  /// Le tampon ou la forme qu'on peut agrandir (le dernier posé).
  int? _selected;
  final Set<String> _stampPictograms = {};
  bool _saving = false;
  Stroke? _current;

  @override
  void initState() {
    super.initState();
    final draft = widget.resume ? ref.read(drawingDraftProvider) : null;
    if (draft != null) {
      _elements = [...draft.elements];
      _paper = draft.paper;
      _earlierSeconds = draft.seconds;
    }
  }

  Color get _currentColor => drawingPalette[_color].$2;

  int get _seconds => _earlierSeconds + _clock.elapsed.inSeconds;

  void _keepDraft() {
    ref
        .read(drawingDraftProvider.notifier)
        .save(
          DrawingDraft(elements: _elements, paper: _paper, seconds: _seconds),
        );
  }

  Offset _fraction(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );

  void _start(Offset local, Size size) {
    final pending = _pending;
    final at = _fraction(local, size);
    if (pending != null) {
      setState(() {
        if (pending.shape != null) {
          _elements.add(
            ShapeMark(shape: pending.shape!, center: at, color: _currentColor),
          );
        } else {
          _elements.add(Stamp(image: pending.image!, center: at));
          if (pending.pictogramId != null) {
            _stampPictograms.add(pending.pictogramId!);
          }
        }
        _selected = _elements.length - 1;
        _pending = null;
        _tool = _Tool.brush;
      });
      _keepDraft();
      return;
    }
    final stroke = Stroke(
      color: _currentColor,
      width: brushSizes[_size],
      eraser: _tool == _Tool.eraser,
      mirror: _mirror,
    )..points.add(at);
    setState(() {
      _selected = null;
      _current = stroke;
      _elements.add(stroke);
    });
  }

  void _move(Offset local, Size size) {
    final stroke = _current;
    if (stroke == null) return;
    setState(() => stroke.points.add(_fraction(local, size)));
  }

  void _end() {
    if (_current == null) return;
    _current = null;
    _keepDraft();
  }

  void _resize(Offset global, Size size) {
    final index = _selected;
    final box = _paperKey.currentContext?.findRenderObject() as RenderBox?;
    if (index == null || box == null || index >= _elements.length) return;
    final local = box.globalToLocal(global);
    final element = _elements[index];
    final center = switch (element) {
      Stamp(:final center) || ShapeMark(:final center) => center,
      _ => null,
    };
    if (center == null) return;
    final c = Offset(center.dx * size.width, center.dy * size.height);
    final short = math.min(size.width, size.height);
    final half = math.max((local.dx - c.dx).abs(), (local.dy - c.dy).abs());
    final next = (half * 2 / short).clamp(0.08, 0.8);
    setState(() {
      switch (element) {
        case Stamp():
          element.size = next;
        case ShapeMark():
          element.size = next;
        case Stroke():
          break;
      }
    });
  }

  void _undo() {
    if (_elements.isEmpty) return;
    setState(() {
      _elements.removeLast();
      _selected = null;
      _current = null;
    });
    _keepDraft();
  }

  Future<void> _clear() async {
    if (_elements.isEmpty) return;
    final ok = await confirmWithPicture(
      context,
      icon: Icons.delete_sweep_rounded,
      semanticLabel: 'drawing.clear_confirm'.tr(),
    );
    if (!ok) return;
    setState(() {
      _elements = [];
      _selected = null;
    });
    ref.read(drawingDraftProvider.notifier).clear();
  }

  Future<void> _openSheet(StampTab tab) async {
    final choice = await showStampSheet(context, initial: tab);
    if (choice == null) return;
    setState(() {
      _pending = choice;
      _tool = choice.shape != null ? _Tool.shape : _Tool.stamp;
    });
  }

  Future<void> _finish() async {
    if (_elements.isEmpty || _saving) return;
    final boundary =
        _paperKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    setState(() {
      _saving = true;
      _selected = null;
    });
    try {
      // Le cadre de sélection disparaît avant la capture.
      await WidgetsBinding.instance.endOfFrame;
      final side = math.max(boundary.size.width, boundary.size.height);
      final image = await boundary.toImage(pixelRatio: savedImageSide / side);
      final colors = {
        for (final e in _elements)
          if (e is Stroke && !e.eraser) e.color.toARGB32(),
        for (final e in _elements)
          if (e is ShapeMark) e.color.toARGB32(),
      };
      if (!mounted) return;
      final saved = await openFinish(
        context,
        FinishRequest(
          image: image,
          kind: Drawing.kindFree,
          seconds: _seconds,
          colorCount: colors.length,
          stampCount: _elements.whereType<Stamp>().length,
          suggestedPictogramIds: [?widget.idea, ..._stampPictograms],
        ),
      );
      if (saved && mounted) {
        ref.read(drawingDraftProvider.notifier).clear();
        context.go(AppRoutes.drawingGallery);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const palette = drawingPalette;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final hint = switch (_pending) {
      null => null,
      _ => 'drawing.place_stamp'.tr(),
    };

    final paper = LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final short = math.min(size.width, size.height);
        final selected = _selected != null && _selected! < _elements.length
            ? _elements[_selected!]
            : null;
        final (selCenter, selSize) = switch (selected) {
          Stamp(:final center, :final size) => (center, size),
          ShapeMark(:final center, :final size) => (center, size),
          _ => (null, 0.0),
        };
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Semantics(
              label: hint ?? 'drawing.canvas'.tr(),
              child: GestureDetector(
                onPanStart: (d) => _start(d.localPosition, size),
                onPanUpdate: (d) => _move(d.localPosition, size),
                onPanEnd: (_) => _end(),
                onTapUp: (d) {
                  _start(d.localPosition, size);
                  _end();
                },
                child: RepaintBoundary(
                  key: _paperKey,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: DrawingLayers(
                      elements: _elements,
                      size: size,
                      paper: _paper,
                    ),
                  ),
                ),
              ),
            ),
            if (_mirror)
              Positioned(
                top: 12,
                bottom: 12,
                left: size.width / 2 - 1.5,
                child: IgnorePointer(
                  child: Container(
                    width: 3,
                    color: DrawingColors.violet.withValues(alpha: 0.4),
                  ),
                ),
              ),
            if (_mirror)
              PositionedDirectional(
                top: 12,
                start: 0,
                end: 0,
                child: IgnorePointer(
                  child: Center(
                    child: _Badge(text: 'drawing.tools.mirror'.tr()),
                  ),
                ),
              ),
            if (hint != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: IgnorePointer(
                  child: Center(child: _Badge(text: hint)),
                ),
              ),
            if (selCenter != null) ...[
              Positioned(
                left: selCenter.dx * size.width - selSize * short / 2,
                top: selCenter.dy * size.height - selSize * short / 2,
                width: selSize * short,
                height: selSize * short,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: DrawingColors.violet.withValues(alpha: 0.7),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: selCenter.dx * size.width + selSize * short / 2 - 24,
                top: selCenter.dy * size.height + selSize * short / 2 - 24,
                child: Semantics(
                  label: 'drawing.resize'.tr(),
                  child: GestureDetector(
                    onPanUpdate: (d) => _resize(d.globalPosition, size),
                    onPanEnd: (_) => _keepDraft(),
                    child: Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: DrawingColors.violet,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );

    final tools = _Tools(
      palette: palette,
      color: _color,
      size: _size,
      tool: _tool,
      mirror: _mirror,
      paper: _paper,
      vertical: wide,
      currentColor: _currentColor,
      onColor: (i) => setState(() {
        _color = i;
        if (_tool == _Tool.eraser) _tool = _Tool.brush;
      }),
      onSize: (i) => setState(() => _size = i),
      onBrush: () => setState(() {
        _tool = _Tool.brush;
        _pending = null;
      }),
      onEraser: () => setState(() {
        _tool = _Tool.eraser;
        _pending = null;
      }),
      onStamp: () => _openSheet(StampTab.pictograms),
      onShape: () => _openSheet(StampTab.shapes),
      onMirror: () => setState(() => _mirror = !_mirror),
      onPaper: (p) {
        setState(() => _paper = p);
        _keepDraft();
      },
    );

    return Scaffold(
      backgroundColor: DrawingColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  RoundToolButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'drawing.back'.tr(),
                    onPressed: () => context.go(AppRoutes.drawing),
                  ),
                  const SizedBox(width: 8),
                  RoundToolButton(
                    icon: Icons.undo_rounded,
                    tooltip: 'drawing.undo'.tr(),
                    onPressed: _elements.isEmpty ? null : _undo,
                  ),
                  const SizedBox(width: 8),
                  RoundToolButton(
                    icon: Icons.delete_sweep_rounded,
                    tooltip: 'drawing.clear'.tr(),
                    onPressed: _elements.isEmpty ? null : _clear,
                  ),
                  const Spacer(),
                  if (coloringPageById(widget.idea ?? '')
                      case final model?) ...[
                    Semantics(
                      label: 'drawing.idea_model'.tr(
                        args: ['drawing.ideas.${model.id}'.tr()],
                      ),
                      child: Container(
                        width: 52,
                        height: 52,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: DrawingColors.violetLine,
                            width: 2,
                          ),
                        ),
                        child: CustomPaint(
                          painter: ColoringThumbnailPainter(model),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  DoneButton(
                    onPressed: _elements.isEmpty || _saving ? null : _finish,
                  ),
                ],
              ),
            ),
            Expanded(
              child: Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1A2D3A45),
                              blurRadius: 18,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: paper,
                      ),
                    ),
                  ),
                  tools,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: DrawingColors.violet,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// La trousse : les crayons, les 5 outils, les tailles et les feuilles.
class _Tools extends StatelessWidget {
  const _Tools({
    required this.palette,
    required this.color,
    required this.size,
    required this.tool,
    required this.mirror,
    required this.paper,
    required this.vertical,
    required this.currentColor,
    required this.onColor,
    required this.onSize,
    required this.onBrush,
    required this.onEraser,
    required this.onStamp,
    required this.onShape,
    required this.onMirror,
    required this.onPaper,
  });

  final List<(String, Color)> palette;
  final int color;
  final int size;
  final _Tool tool;
  final bool mirror;
  final Paper paper;

  /// Tablette : la trousse est à côté de la toile.
  final bool vertical;
  final Color currentColor;
  final ValueChanged<int> onColor;
  final ValueChanged<int> onSize;
  final VoidCallback onBrush;
  final VoidCallback onEraser;
  final VoidCallback onStamp;
  final VoidCallback onShape;
  final VoidCallback onMirror;
  final ValueChanged<Paper> onPaper;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final eraser = tool == _Tool.eraser;
    final toolButtons = [
      (Icons.brush_rounded, 'brush', tool == _Tool.brush, onBrush),
      (Icons.auto_fix_normal_rounded, 'eraser', eraser, onEraser),
      (Icons.approval_rounded, 'stamps', tool == _Tool.stamp, onStamp),
      (Icons.category_rounded, 'shapes', tool == _Tool.shape, onShape),
      (Icons.flip_rounded, 'mirror', mirror, onMirror),
    ];

    final crayons = Wrap(
      spacing: vertical ? 6 : 4,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        for (final (i, (key, c)) in palette.indexed)
          Crayon(
            color: c,
            label: 'drawing.colors.$key'.tr(),
            selected: !eraser && i == color,
            onTap: () => onColor(i),
          ),
      ],
    );

    final toolRow = Row(
      children: [
        for (final (i, (icon, key, selected, onTap))
            in toolButtons.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              button: true,
              selected: selected,
              label: 'drawing.tools.$key'.tr(),
              child: Material(
                color: selected ? DrawingColors.violetPale : scheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: selected
                        ? DrawingColors.violet
                        : DrawingColors.violetPale,
                    width: 2.5,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: onTap,
                  child: SizedBox(
                    height: 72,
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon, size: 28, color: scheme.onSurface),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'drawing.tools.$key'.tr(),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: scheme.onSurface,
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
          ),
        ],
      ],
    );

    final sizesAndPapers = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final (i, _) in brushSizes.indexed)
          ColorDot(
            color: scheme.surface,
            label: 'drawing.brush_${i + 1}'.tr(),
            selected: i == size,
            onTap: () => onSize(i),
            child: Center(
              child: Container(
                width: 10.0 + i * 9,
                height: 10.0 + i * 9,
                decoration: BoxDecoration(
                  color: eraser ? DrawingColors.muted : currentColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        const SizedBox(width: 8),
        for (final p in Paper.values)
          Semantics(
            button: true,
            selected: p == paper,
            label: 'drawing.papers.${p.name}'.tr(),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => onPaper(p),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: p.color,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: p == paper
                        ? DrawingColors.violet
                        : const Color(0xFFE8E1D3),
                    width: 2.5,
                  ),
                ),
                child: p == Paper.dots
                    ? const Icon(
                        Icons.grid_4x4_rounded,
                        size: 20,
                        color: DrawingColors.violetLine,
                      )
                    : null,
              ),
            ),
          ),
      ],
    );

    return Container(
      width: vertical ? 340 : null,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: vertical
            ? const BorderRadiusDirectional.horizontal(
                start: Radius.circular(28),
              )
            : const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x142D3A45),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            crayons,
            const SizedBox(height: 10),
            toolRow,
            const SizedBox(height: 10),
            sizesAndPapers,
          ],
        ),
      ),
    );
  }
}
