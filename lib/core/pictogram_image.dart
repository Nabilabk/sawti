import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';

/// L'image d'un pictogramme : un fichier de `assets/` pour ceux de base,
/// une photo `data:image/...;base64,...` pour ceux ajoutés par le parent.
class PictogramImage extends StatefulWidget {
  const PictogramImage(this.image, {super.key, this.fit = BoxFit.contain});

  /// Chemin `assets/...` ou photo `data:...`.
  final String image;
  final BoxFit fit;

  @override
  State<PictogramImage> createState() => _PictogramImageState();
}

class _PictogramImageState extends State<PictogramImage> {
  /// La photo décodée, gardée tant que [PictogramImage.image] ne change
  /// pas : sinon elle serait redécodée (et clignoterait) à chaque rebuild.
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _bytes = _decode(widget.image);
  }

  @override
  void didUpdateWidget(PictogramImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.image != widget.image) _bytes = _decode(widget.image);
  }

  static Uint8List? _decode(String image) {
    if (!image.startsWith('data:')) return null;
    try {
      return base64Decode(image.substring(image.indexOf(',') + 1));
    } on FormatException {
      return null;
    }
  }

  Widget _error(BuildContext context, Object error, StackTrace? stackTrace) {
    return const Icon(
      Icons.image_not_supported_outlined,
      size: 48,
      color: AppTheme.primary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes != null) {
      return Image.memory(bytes, fit: widget.fit, errorBuilder: _error);
    }
    if (widget.image.startsWith('data:')) {
      return _error(context, 'Photo illisible', null);
    }
    return Image.asset(widget.image, fit: widget.fit, errorBuilder: _error);
  }
}
