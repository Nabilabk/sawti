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

/// Colorier une page. « Comme je veux » : un appui remplit la zone touchée
/// avec la couleur choisie. « Avec les numéros » : chaque zone porte le
/// numéro de sa couleur ; les zones du numéro choisi ont un rond violet ;
/// une barre montre ce qui est fait. Pas d'erreur possible : on peut
/// toujours changer. « Annuler », « Tout effacer » (confirmation par une
/// image) et « J'ai fini ». Aucun son, aucune animation.
class ColoringScreen extends ConsumerStatefulWidget {
  const ColoringScreen({super.key, required this.page});

  final ColoringPage page;

  @override
  ConsumerState<ColoringScreen> createState() => _ColoringScreenState();
}

class _ColoringScreenState extends ConsumerState<ColoringScreen> {
  final Stopwatch _clock = Stopwatch()..start();

  /// Les pixels de la page (RGBA), modifiés à chaque remplissage.
  Uint8List? _pixels;
  Uint8List? _blank;
  ui.Image? _image;

  /// Les pixels d'avant les derniers remplissages (« Annuler »). Peu
  /// nombreux : chaque copie pèse 2,5 Mo.
  final List<Uint8List> _history = [];
  static const int _maxHistory = 5;

  late bool _numbers = widget.page.zones.isNotEmpty;
  int _color = 0;
  int _number = 1;
  final Set<int> _usedColors = {};
  bool _saving = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final image = await renderColoringPage(widget.page);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (!mounted || data == null) return;
    final pixels = data.buffer.asUint8List();
    setState(() {
      _image = image;
      _pixels = pixels;
      _blank = Uint8List.fromList(pixels);
    });
  }

  Future<void> _show(Uint8List pixels) async {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      coloringSize,
      coloringSize,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final image = await completer.future;
    if (!mounted) {
      image.dispose();
      return;
    }
    final old = _image;
    setState(() => _image = image);
    old?.dispose();
  }

  Color get _fillColor {
    if (_numbers) return widget.page.colorOf(_number);
    final palette = ref.read(drawingCalmProvider)
        ? calmPalette
        : drawingPalette;
    return palette[_color.clamp(0, palette.length - 1)].$2;
  }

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

  Future<void> _fill(Offset local, double side) async {
    final pixels = _pixels;
    if (pixels == null || _busy) return;
    final x = (local.dx / side * coloringSize).floor();
    final y = (local.dy / side * coloringSize).floor();
    final color = _fillColor;
    final before = Uint8List.fromList(pixels);
    if (!floodFill(pixels, coloringSize, coloringSize, x, y, color)) return;
    _usedColors.add(color.toARGB32());
    _history.add(before);
    if (_history.length > _maxHistory) _history.removeAt(0);
    _busy = true;
    try {
      await _show(pixels);
    } finally {
      _busy = false;
    }
  }

  Future<void> _undo() async {
    if (_history.isEmpty) return;
    final previous = _history.removeLast();
    _pixels = previous;
    await _show(previous);
  }

  Future<void> _clear() async {
    final blank = _blank;
    if (blank == null || _history.isEmpty) return;
    final ok = await confirmWithPicture(
      context,
      icon: Icons.delete_sweep_rounded,
      semanticLabel: 'drawing.clear_confirm'.tr(),
    );
    if (!ok) return;
    _history.clear();
    _pixels = Uint8List.fromList(blank);
    await _show(_pixels!);
  }

  Future<void> _finish() async {
    final image = _image;
    if (image == null || _history.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      final saved = await openFinish(
        context,
        FinishRequest(
          image: image,
          kind: Drawing.kindColoring,
          page: widget.page.id,
          seconds: _clock.elapsed.inSeconds,
          colorCount: _usedColors.length,
        ),
      );
      if (saved && mounted) context.go(AppRoutes.drawingGallery);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final colored = _history.isNotEmpty;
    final calm = ref.watch(drawingCalmProvider);
    final palette = calm ? calmPalette : drawingPalette;
    final page = widget.page;
    final zones = page.zones;
    final doneCount = zones.where(_done).length;
    final numbers = [for (var n = 1; n <= page.legend.length; n++) n];
    bool numberDone(int n) => zones.where((z) => z.n == n).every(_done);

    final sheet = image == null
        ? const Center(child: CircularProgressIndicator())
        : Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final side = constraints.maxWidth;
                  final scale = side / coloringSize;
                  return Semantics(
                    label: 'drawing.coloring_canvas'.tr(
                      args: ['drawing.pages.${page.id}'.tr()],
                    ),
                    child: GestureDetector(
                      onTapUp: (d) => _fill(d.localPosition, side),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RawImage(image: image, fit: BoxFit.contain),
                          ),
                          if (_numbers)
                            for (final zone in zones)
                              if (!_done(zone))
                                Positioned(
                                  left: zone.x * scale - 15,
                                  top: zone.y * scale - 15,
                                  child: IgnorePointer(
                                    child: _ZoneNumber(
                                      number: zone.n,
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

    final freePalette = Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.center,
      children: [
        for (final (i, (key, c)) in palette.indexed)
          ColorDot(
            color: c,
            size: 56,
            label: 'drawing.colors.$key'.tr(),
            selected: i == _color.clamp(0, palette.length - 1),
            onTap: () => setState(() => _color = i),
          ),
      ],
    );

    final legend = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (final n in numbers)
              Semantics(
                button: true,
                selected: n == _number,
                label: 'drawing.number_label'.tr(args: ['$n']),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => setState(() => _number = n),
                  child: Container(
                    height: 64,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: n == _number
                          ? DrawingColors.violetPale
                          : Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: n == _number
                            ? DrawingColors.violet
                            : const Color(0xFFF0EBE0),
                        width: n == _number ? 3 : 2,
                      ),
                    ),
                    child: ExcludeSemantics(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: page.colorOf(n),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: DrawingColors.ink,
                                width: 2,
                              ),
                            ),
                            child: Text(
                              '$n',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: DrawingColors.ink,
                              ),
                            ),
                          ),
                          if (numberDone(n)) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.check_rounded,
                              color: DrawingColors.green,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: zones.isEmpty ? 0 : doneCount / zones.length,
                  minHeight: 12,
                  color: const Color(0xFF81C784),
                  backgroundColor: const Color(0xFFF4EFE6),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'drawing.progress'.tr(args: ['$doneCount', '${zones.length}']),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ],
    );

    final tools = Container(
      width: wide ? 320 : null,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (zones.isNotEmpty) ...[
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text('drawing.mode_free'.tr()),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text('drawing.mode_numbers'.tr()),
                  ),
                ],
                selected: {_numbers},
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onSelectionChanged: (s) => setState(() => _numbers = s.first),
              ),
              const SizedBox(height: 12),
            ],
            if (_numbers) legend else freePalette,
            if (_numbers) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1C9),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'drawing.numbers_hint'.tr(),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DrawingColors.ink,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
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
                  RoundToolButton(
                    icon: Icons.undo_rounded,
                    tooltip: 'drawing.undo'.tr(),
                    onPressed: colored ? _undo : null,
                  ),
                  const SizedBox(width: 8),
                  RoundToolButton(
                    icon: Icons.delete_sweep_rounded,
                    tooltip: 'drawing.clear'.tr(),
                    onPressed: colored ? _clear : null,
                  ),
                  const SizedBox(width: 8),
                  DoneButton(onPressed: colored && !_saving ? _finish : null),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Flex(
                  direction: wide ? Axis.horizontal : Axis.vertical,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: sheet,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12, height: 12),
                    if (wide)
                      tools
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 260),
                        child: tools,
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

/// Le numéro d'une zone ; celles du numéro choisi ont un rond violet.
class _ZoneNumber extends StatelessWidget {
  const _ZoneNumber({required this.number, required this.highlighted});

  final int number;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: highlighted ? DrawingColors.violet : DrawingColors.ink,
          width: highlighted ? 4 : 2,
        ),
      ),
      child: Text(
        '$number',
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
          color: DrawingColors.ink,
        ),
      ),
    );
  }
}
