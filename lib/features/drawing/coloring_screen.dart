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
import 'drawing_tools.dart';

/// Colorier une page : un appui remplit la zone touchée avec la couleur
/// choisie. « Annuler », « Tout effacer » (confirmation par une image) et
/// « J'ai fini ». Aucun son, aucune animation.
class ColoringScreen extends ConsumerStatefulWidget {
  const ColoringScreen({super.key, required this.page});

  final ColoringPage page;

  @override
  ConsumerState<ColoringScreen> createState() => _ColoringScreenState();
}

class _ColoringScreenState extends ConsumerState<ColoringScreen> {
  /// Les pixels de la page (RGBA), modifiés à chaque remplissage.
  Uint8List? _pixels;
  Uint8List? _blank;
  ui.Image? _image;

  /// Les pixels d'avant les derniers remplissages (« Annuler »). Peu
  /// nombreux : chaque copie pèse 2,5 Mo.
  final List<Uint8List> _history = [];
  static const int _maxHistory = 5;

  Color _color = drawingPalette.first.$2;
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

  Future<void> _fill(Offset local, double side) async {
    final pixels = _pixels;
    if (pixels == null || _busy) return;
    final x = (local.dx / side * coloringSize).floor();
    final y = (local.dy / side * coloringSize).floor();
    final before = Uint8List.fromList(pixels);
    if (!floodFill(pixels, coloringSize, coloringSize, x, y, _color)) return;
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
      final saved = await finishDrawing(
        context,
        ref,
        image: image,
        kind: Drawing.kindColoring,
        page: widget.page.id,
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

    final page = image == null
        ? const Center(child: CircularProgressIndicator())
        : Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final side = constraints.maxWidth;
                  return Semantics(
                    label: 'drawing.coloring_canvas'.tr(
                      args: ['drawing.pages.${widget.page.id}'.tr()],
                    ),
                    child: GestureDetector(
                      onTapUp: (d) => _fill(d.localPosition, side),
                      child: RawImage(image: image, fit: BoxFit.contain),
                    ),
                  );
                },
              ),
            ),
          );

    final palette = SingleChildScrollView(
      scrollDirection: wide ? Axis.vertical : Axis.horizontal,
      padding: const EdgeInsets.all(4),
      child: Wrap(
        direction: wide ? Axis.horizontal : Axis.vertical,
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final (key, c) in drawingPalette)
            ColorDot(
              color: c,
              size: 56,
              label: 'drawing.colors.$key'.tr(),
              selected: c == _color,
              onTap: () => setState(() => _color = c),
            ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text('drawing.pages.${widget.page.id}'.tr()),
        actions: [
          IconButton(
            tooltip: 'drawing.undo'.tr(),
            iconSize: 30,
            onPressed: colored ? _undo : null,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'drawing.clear'.tr(),
            iconSize: 30,
            onPressed: colored ? _clear : null,
            icon: const Icon(Icons.delete_sweep_rounded),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilledButton.icon(
              onPressed: colored && !_saving ? _finish : null,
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
              Expanded(child: page),
              const SizedBox(width: 8, height: 8),
              SizedBox(
                width: wide ? 140 : null,
                height: wide ? null : 136,
                child: palette,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
