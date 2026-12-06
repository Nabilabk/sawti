import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../data/models/drawing.dart';
import 'coloring_pages.dart';
import 'drawing_prefs.dart';
import 'drawing_tools.dart';
import 'finish_screen.dart';

/// Les outils de « Comme je veux ».
enum ColoringTool { fill, pencil, eraser }

/// Colorier une page, en deux façons :
/// - « Comme je veux » : Remplir (un appui remplit la zone), Crayon (on
///   colorie avec le doigt ; le trait reste dans la zone où il a commencé)
///   et Gomme (un appui efface la zone).
/// - « Comme le modèle » : un petit modèle en couleur ; chaque zone a une
///   pastille de sa couleur (rien à lire) ; celles de la couleur choisie
///   ont un rond violet ; des ronds montrent ce qui est fait. Pas
///   d'erreur possible : on peut toujours changer.
/// « Annuler », « Tout effacer » (confirmation par une image) et « J'ai
/// fini ». Le coloriage pas fini est gardé sur l'appareil (« Continue ton
/// coloriage »). Aucun son, aucune animation.
class ColoringScreen extends ConsumerStatefulWidget {
  const ColoringScreen({super.key, required this.page});

  final ColoringPage page;

  @override
  ConsumerState<ColoringScreen> createState() => _ColoringScreenState();
}

class _ColoringScreenState extends ConsumerState<ColoringScreen> {
  final Stopwatch _clock = Stopwatch()..start();
  int _seconds = 0;

  /// Les pixels de la page (RGBA), modifiés à chaque coup de couleur.
  Uint8List? _pixels;
  Uint8List? _blank;
  ui.Image? _image;
  ui.Image? _model;

  /// Les pixels d'avant les derniers changements (« Annuler »). Peu
  /// nombreux : chaque copie pèse 2,5 Mo.
  final List<Uint8List> _history = [];
  static const int _maxHistory = 5;

  /// Vrai dès que la page n'est plus vierge (ou reprise d'un coloriage).
  bool _changed = false;

  bool _modelMode = false;
  ColoringTool _tool = ColoringTool.fill;
  int _color = 5;
  int _number = 1;
  final Set<int> _usedColors = {};
  bool _saving = false;
  bool _busy = false;

  /// Le trait du crayon en cours (coordonnées de la page), sa zone et
  /// l'image de sa zone (pour le montrer sans déborder).
  List<Offset>? _stroke;
  Uint8List? _strokeMask;
  ui.Image? _strokeMaskImage;
  static const double _pencilRadius = 18;

  late final ColoringDraftNotifier _drafts = ref.read(
    coloringDraftProvider.notifier,
  );
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      unawaited(_saveDraft());
    }
    _image?.dispose();
    _model?.dispose();
    _strokeMaskImage?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final page = widget.page;
    final image = await renderColoringPage(page);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (!mounted || data == null) return;
    final blank = data.buffer.asUint8List();

    var pixels = Uint8List.fromList(blank);
    var resumed = false;
    final draft = ref.read(coloringDraftProvider);
    if (draft != null && draft.page == page.id) {
      final saved = await _decodePng(draft.png);
      if (saved != null) {
        pixels = saved;
        resumed = true;
        _seconds = draft.seconds;
      }
    }

    ui.Image? model;
    if (page.zones.isNotEmpty) {
      model = await _toImage(modelPixels(page, blank));
    }
    final shown = await _toImage(pixels);
    if (!mounted) {
      model?.dispose();
      shown.dispose();
      return;
    }
    setState(() {
      _blank = blank;
      _pixels = pixels;
      _image = shown;
      _model = model;
      _changed = resumed;
    });
  }

  /// Les pixels d'un coloriage gardé, s'il a la bonne taille.
  Future<Uint8List?> _decodePng(Uint8List png) async {
    try {
      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      codec.dispose();
      if (image.width != coloringSize || image.height != coloringSize) {
        image.dispose();
        return null;
      }
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data == null
          ? null
          : Uint8List.fromList(data.buffer.asUint8List());
    } catch (error) {
      debugPrint('Coloriage gardé illisible : $error');
      return null;
    }
  }

  Future<ui.Image> _toImage(Uint8List pixels) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      coloringSize,
      coloringSize,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Future<void> _show(Uint8List pixels) async {
    final image = await _toImage(pixels);
    if (!mounted) {
      image.dispose();
      return;
    }
    final old = _image;
    setState(() => _image = image);
    old?.dispose();
  }

  // ---------------------------------------------------------- l'enregistrement

  int get _elapsed => _seconds + _clock.elapsed.inSeconds;

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _saveDraft);
  }

  /// Garde le coloriage sur l'appareil, ou l'efface s'il est vierge.
  Future<void> _saveDraft() async {
    final image = _image;
    if (image == null) return;
    if (!_changed) {
      _drafts.clearPage(widget.page.id);
      return;
    }
    // Copié tout de suite : l'écran peut se fermer pendant l'encodage.
    final copy = image.clone();
    final page = widget.page.id;
    final seconds = _elapsed;
    try {
      final data = await copy.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      _drafts.save(
        ColoringDraft(
          page: page,
          png: data.buffer.asUint8List(),
          seconds: seconds,
        ),
      );
    } catch (error) {
      debugPrint('Coloriage non gardé : $error');
    } finally {
      copy.dispose();
    }
  }

  // ------------------------------------------------------------- colorier

  Color get _currentColor =>
      _modelMode ? widget.page.colorOf(_number) : drawingPalette[_color].$2;

  /// Vrai si la zone a déjà la couleur de son numéro.
  bool _done(ColoringZone zone) {
    final pixels = _pixels;
    if (pixels == null) return false;
    final i = (zone.y.round() * coloringSize + zone.x.round()) * 4;
    final c = widget.page.colorOf(zone.n);
    int channel(double v) => (v * 255).round();
    return (pixels[i] - channel(c.r)).abs() <= 12 &&
        (pixels[i + 1] - channel(c.g)).abs() <= 12 &&
        (pixels[i + 2] - channel(c.b)).abs() <= 12;
  }

  Offset _toPage(Offset local, double side) => local * (coloringSize / side);

  void _remember(Uint8List before) {
    _history.add(before);
    if (_history.length > _maxHistory) _history.removeAt(0);
  }

  Future<void> _commit() async {
    _changed = true;
    _busy = true;
    try {
      await _show(_pixels!);
    } finally {
      _busy = false;
    }
    _scheduleSave();
  }

  Future<void> _tap(Offset local, double side) async {
    final pixels = _pixels;
    final blank = _blank;
    if (pixels == null || blank == null || _busy) return;
    final p = _toPage(local, side);
    final x = p.dx.floor(), y = p.dy.floor();
    final tool = _modelMode ? ColoringTool.fill : _tool;
    final before = Uint8List.fromList(pixels);
    switch (tool) {
      case ColoringTool.fill:
        final color = _currentColor;
        if (!floodFill(pixels, coloringSize, coloringSize, x, y, color)) {
          return;
        }
        _usedColors.add(color.toARGB32());
      case ColoringTool.eraser:
        final mask = zoneMask(blank, coloringSize, coloringSize, x, y);
        if (mask == null) return;
        eraseZone(pixels, blank, mask);
      case ColoringTool.pencil:
        final mask = zoneMask(blank, coloringSize, coloringSize, x, y);
        if (mask == null) return;
        final color = _currentColor;
        paintStroke(
          pixels,
          mask,
          coloringSize,
          coloringSize,
          [p],
          _pencilRadius,
          color,
        );
        _usedColors.add(color.toARGB32());
    }
    _remember(before);
    await _commit();
  }

  void _strokeStart(Offset local, double side) {
    final blank = _blank;
    if (blank == null || _busy) return;
    final p = _toPage(local, side);
    final mask = zoneMask(
      blank,
      coloringSize,
      coloringSize,
      p.dx.floor(),
      p.dy.floor(),
    );
    if (mask == null) return;
    setState(() {
      _stroke = [p];
      _strokeMask = mask;
    });
    unawaited(
      maskImage(mask, coloringSize, coloringSize).then((image) {
        if (!mounted || !identical(_strokeMask, mask)) {
          image.dispose();
          return;
        }
        final old = _strokeMaskImage;
        setState(() => _strokeMaskImage = image);
        old?.dispose();
      }),
    );
  }

  void _strokeMove(Offset local, double side) {
    final stroke = _stroke;
    if (stroke == null) return;
    setState(() => stroke.add(_toPage(local, side)));
  }

  Future<void> _strokeEnd() async {
    final stroke = _stroke;
    final mask = _strokeMask;
    final pixels = _pixels;
    if (stroke == null || mask == null || pixels == null) return;
    final color = _currentColor;
    _remember(Uint8List.fromList(pixels));
    paintStroke(
      pixels,
      mask,
      coloringSize,
      coloringSize,
      stroke,
      _pencilRadius,
      color,
    );
    _usedColors.add(color.toARGB32());
    await _commit();
    // Le trait est dans l'image : on enlève celui du dessus.
    if (!mounted) return;
    final old = _strokeMaskImage;
    setState(() {
      _stroke = null;
      _strokeMask = null;
      _strokeMaskImage = null;
    });
    old?.dispose();
  }

  Future<void> _undo() async {
    if (_history.isEmpty) return;
    _pixels = _history.removeLast();
    await _show(_pixels!);
    _scheduleSave();
  }

  Future<void> _clear() async {
    final blank = _blank;
    if (blank == null || !_changed) return;
    final ok = await confirmWithPicture(
      context,
      icon: Icons.delete_sweep_rounded,
      semanticLabel: 'drawing.clear_confirm'.tr(),
    );
    if (!ok) return;
    _history.clear();
    _pixels = Uint8List.fromList(blank);
    _changed = false;
    await _show(_pixels!);
    _saveTimer?.cancel();
    _drafts.clearPage(widget.page.id);
  }

  Future<void> _finish() async {
    final image = _image;
    if (image == null || !_changed || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await openFinish(
        context,
        FinishRequest(
          image: image,
          kind: Drawing.kindColoring,
          page: widget.page.id,
          seconds: _elapsed,
          colorCount: _usedColors.length,
        ),
      );
      if (saved) {
        _saveTimer?.cancel();
        _drafts.clearPage(widget.page.id);
        _changed = false;
        if (mounted) context.go(AppRoutes.drawingGallery);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ------------------------------------------------------------- l'écran

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final page = widget.page;
    final zones = page.zones;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final doneCount = zones.where(_done).length;
    final numbers = [for (var n = 1; n <= page.legend.length; n++) n];
    bool numberDone(int n) => zones.where((z) => z.n == n).every(_done);
    final pencil = !_modelMode && _tool == ColoringTool.pencil;

    final image = _image;
    final sheet = Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(color: Color(0x1A2D3A45), offset: Offset(0, 3)),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 1,
        child: image == null
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
                builder: (context, constraints) {
                  final side = constraints.maxWidth;
                  final scale = side / coloringSize;
                  return Semantics(
                    label: 'drawing.coloring_canvas'.tr(
                      args: ['drawing.pages.${page.id}'.tr()],
                    ),
                    child: GestureDetector(
                      onTapUp: (d) => _tap(d.localPosition, side),
                      onPanStart: pencil
                          ? (d) => _strokeStart(d.localPosition, side)
                          : null,
                      onPanUpdate: pencil
                          ? (d) => _strokeMove(d.localPosition, side)
                          : null,
                      onPanEnd: pencil ? (_) => _strokeEnd() : null,
                      onPanCancel: pencil ? _strokeEnd : null,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RawImage(image: image, fit: BoxFit.contain),
                          ),
                          if (_stroke != null)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: CustomPaint(
                                  painter: _LiveStrokePainter(
                                    points: _stroke!,
                                    color: _currentColor,
                                    mask: _strokeMaskImage,
                                    radius: _pencilRadius,
                                    length: _stroke!.length,
                                  ),
                                ),
                              ),
                            ),
                          if (_modelMode)
                            for (final zone in zones)
                              if (!_done(zone))
                                Positioned(
                                  left: zone.x * scale - 17,
                                  top: zone.y * scale - 17,
                                  child: IgnorePointer(
                                    child: _ZoneDot(
                                      color: page.colorOf(zone.n),
                                      highlighted: zone.n == _number,
                                    ),
                                  ),
                                ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );

    final modeSwitch = zones.isEmpty
        ? null
        : SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: false,
                label: Text('drawing.mode_free'.tr()),
              ),
              ButtonSegment(
                value: true,
                label: Text('drawing.mode_model'.tr()),
              ),
            ],
            selected: {_modelMode},
            style: SegmentedButton.styleFrom(
              minimumSize: const Size(0, 48),
              backgroundColor: colors.surface,
              selectedBackgroundColor: DrawingColors.violetPale,
              selectedForegroundColor: DrawingColors.violetDark,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            onSelectionChanged: (s) => setState(() => _modelMode = s.first),
          );

    // IntrinsicHeight : les deux cartes ont la même hauteur, même dans une
    // colonne qui ne limite pas la hauteur (tablette : panneau qui défile).
    final model = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            decoration: _card(colors),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 76,
                  child: _model == null
                      ? null
                      : Semantics(
                          image: true,
                          label: 'drawing.model'.tr(),
                          child: RawImage(image: _model, fit: BoxFit.contain),
                        ),
                ),
                ExcludeSemantics(
                  child: Text(
                    'drawing.model'.tr(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: _card(colors),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doneCount == zones.length
                        ? 'drawing.model_done'.tr()
                        : 'drawing.model_hint'.tr(),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: doneCount == zones.length
                          ? DrawingColors.green
                          : colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Semantics(
                    label: 'drawing.progress'.tr(
                      args: ['$doneCount', '${zones.length}'],
                    ),
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (var i = 0; i < zones.length; i++)
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < doneCount
                                  ? DrawingColors.violet
                                  : Colors.transparent,
                              border: Border.all(
                                color: i < doneCount
                                    ? DrawingColors.violet
                                    : DrawingColors.violetLine,
                                width: 2,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final eraser = !_modelMode && _tool == ColoringTool.eraser;
    final current = Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: eraser ? Colors.white : _currentColor,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: const [
              BoxShadow(color: DrawingColors.violetLine, spreadRadius: 2),
            ],
          ),
          child: eraser
              ? const Icon(
                  Icons.auto_fix_normal_rounded,
                  color: DrawingColors.ink,
                )
              : null,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _modelMode
                ? ''
                : eraser
                ? 'drawing.tools.eraser'.tr()
                : 'drawing.colors.${drawingPalette[_color].$1}'.tr(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: colors.onSurface,
            ),
          ),
        ),
        RoundToolButton(
          icon: Icons.undo_rounded,
          tooltip: 'drawing.undo'.tr(),
          onPressed: _history.isNotEmpty ? _undo : null,
        ),
        const SizedBox(width: 8),
        RoundToolButton(
          icon: Icons.delete_sweep_rounded,
          tooltip: 'drawing.clear'.tr(),
          onPressed: _changed ? _clear : null,
        ),
      ],
    );

    final tools = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          for (final (tool, icon, label) in [
            (
              ColoringTool.fill,
              Icons.format_color_fill_rounded,
              'drawing.tools.fill',
            ),
            (ColoringTool.pencil, Icons.edit_rounded, 'drawing.tools.pencil'),
            (
              ColoringTool.eraser,
              Icons.auto_fix_normal_rounded,
              'drawing.tools.eraser',
            ),
          ])
            Expanded(
              child: _ToolPill(
                icon: icon,
                label: label.tr(),
                selected: _tool == tool,
                onTap: () => setState(() => _tool = tool),
              ),
            ),
        ],
      ),
    );

    final palette = _modelMode
        ? Wrap(
            spacing: 14,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (final n in numbers)
                _Swatch(
                  color: page.colorOf(n),
                  label: 'drawing.model_color'.tr(args: ['$n']),
                  selected: n == _number,
                  done: numberDone(n),
                  onTap: () => setState(() => _number = n),
                ),
            ],
          )
        : Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final (i, (key, c)) in drawingPalette.indexed)
                _Swatch(
                  color: c,
                  label: 'drawing.colors.$key'.tr(),
                  selected: !eraser && i == _color,
                  onTap: () => setState(() {
                    _color = i;
                    if (_tool == ColoringTool.eraser) {
                      _tool = ColoringTool.fill;
                    }
                  }),
                ),
            ],
          );

    final controls = <Widget>[
      ?modeSwitch,
      if (_modelMode) model,
      current,
      if (!_modelMode) tools,
      palette,
    ];

    final topBar = Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          RoundToolButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'drawing.back'.tr(),
            onPressed: () => context.go(AppRoutes.coloring),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'drawing.pages.${page.id}'.tr(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: DrawingColors.ink,
              ),
            ),
          ),
          DoneButton(onPressed: _changed && !_saving ? _finish : null),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: DrawingColors.background,
      body: SafeArea(
        child: Column(
          children: [
            topBar,
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: wide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: Center(child: sheet)),
                          const SizedBox(width: 20),
                          SizedBox(
                            width: 380,
                            child: SingleChildScrollView(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final c in controls) ...[
                                    c,
                                    const SizedBox(height: 14),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (modeSwitch != null) ...[
                            modeSwitch,
                            const SizedBox(height: 10),
                          ],
                          if (_modelMode) ...[
                            model,
                            const SizedBox(height: 10),
                          ],
                          Expanded(child: Center(child: sheet)),
                          const SizedBox(height: 10),
                          current,
                          const SizedBox(height: 10),
                          if (!_modelMode) ...[
                            tools,
                            const SizedBox(height: 10),
                          ],
                          palette,
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  BoxDecoration _card(ColorScheme colors) => BoxDecoration(
    color: colors.surface,
    borderRadius: BorderRadius.circular(22),
    boxShadow: const [
      BoxShadow(color: Color(0x1A2D3A45), offset: Offset(0, 3)),
    ],
  );
}

/// Le trait du crayon pendant qu'on colorie, coupé à sa zone (rien tant
/// que l'image de la zone n'est pas prête : quelques millisecondes).
class _LiveStrokePainter extends CustomPainter {
  const _LiveStrokePainter({
    required this.points,
    required this.color,
    required this.mask,
    required this.radius,
    required this.length,
  });

  final List<Offset> points;
  final Color color;
  final ui.Image? mask;
  final double radius;

  /// Le nombre de points : la liste grandit sans changer d'objet.
  final int length;

  @override
  void paint(Canvas canvas, Size size) {
    final mask = this.mask;
    if (mask == null || points.isEmpty) return;
    final scale = size.width / coloringSize;
    const page = Rect.fromLTWH(0, 0, 800, 800);
    canvas
      ..save()
      ..scale(scale)
      ..saveLayer(page, Paint());
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    canvas
      ..drawPath(path, paint)
      ..drawCircle(points.first, radius, paint..style = PaintingStyle.fill)
      ..drawImage(mask, Offset.zero, Paint()..blendMode = BlendMode.dstIn)
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_LiveStrokePainter old) =>
      old.length != length ||
      old.mask != mask ||
      old.color != color ||
      !identical(old.points, points);
}

/// Un outil (Remplir, Crayon, Gomme) : le choisi est sur fond blanc.
class _ToolPill extends StatelessWidget {
  const _ToolPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? colors.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 22, color: colors.onSurface),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: selected
                            ? FontWeight.w900
                            : FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un grand rond de couleur : le choisi a un anneau violet et une coche ;
/// [done] (« Comme le modèle ») : une coche verte, toutes ses zones sont
/// faites.
class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
    this.done = false,
  });

  final Color color;
  final String label;
  final bool selected;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        child: SizedBox.square(
          dimension: 60,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: selected
                          ? DrawingColors.violet
                          : const Color(0xFFE6DED2),
                      spreadRadius: selected ? 4 : 2,
                    ),
                  ],
                ),
                child: selected
                    ? const Center(
                        child: Icon(
                          Icons.check_rounded,
                          size: 28,
                          color: DrawingColors.ink,
                        ),
                      )
                    : null,
              ),
              if (done)
                Positioned(
                  right: -8,
                  top: -8,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: DrawingColors.green,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: DrawingColors.background,
                        width: 3,
                      ),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La pastille d'une zone (« Comme le modèle ») : la couleur à mettre ;
/// celles de la couleur choisie ont un rond violet.
class _ZoneDot extends StatelessWidget {
  const _ZoneDot({required this.color, required this.highlighted});

  final Color color;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: highlighted ? DrawingColors.violet : Colors.transparent,
      ),
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
        ),
      ),
    );
  }
}
