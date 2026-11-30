import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';

/// Charge à l'avance les images [images] (pictogrammes `assets/...` ou
/// adresses `https://...`, gardées en cache sur l'appareil), pour qu'elles
/// s'affichent sans attendre. Les photos `data:` sont ignorées.
Future<void> precachePictograms(
  BuildContext context,
  Iterable<String> images,
) async {
  for (final image in images.toSet()) {
    if (!context.mounted) return;
    final ImageProvider? provider = image.startsWith('assets/')
        ? AssetImage(assetImagePath(image))
        : image.startsWith('http')
        ? CachedNetworkImageProvider(image)
        : null;
    if (provider == null) continue;
    // Sans Internet, une image en ligne peut manquer : ce n'est pas grave.
    await precacheImage(provider, context, onError: (_, _) {});
  }
}

/// Les images de l'app sont en WebP depuis la semaine 6. Les chemins
/// `.png` déjà enregistrés (pictogrammes de base copiés chez l'enfant,
/// histoires et modèles partagés) sont redirigés vers le fichier `.webp`.
String assetImagePath(String image) =>
    image.startsWith('assets/') && image.endsWith('.png')
    ? '${image.substring(0, image.length - 4)}.webp'
    : image;

/// L'image d'un pictogramme : un fichier de `assets/` pour ceux de base,
/// une photo `data:image/...;base64,...` pour ceux ajoutés par le parent,
/// ou une adresse `https://...` (ARASAAC), gardée en cache sur l'appareil
/// pour rester visible sans Internet.
class PictogramImage extends StatefulWidget {
  const PictogramImage(this.image, {super.key, this.fit = BoxFit.contain});

  /// Chemin `assets/...`, photo `data:...` ou adresse `https://...`.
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
    if (widget.image.startsWith('http')) {
      return CachedNetworkImage(
        imageUrl: widget.image,
        fit: widget.fit,
        placeholder: (context, url) =>
            const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        errorWidget: (context, url, error) => _error(context, error, null),
      );
    }
    return Image.asset(
      assetImagePath(widget.image),
      fit: widget.fit,
      errorBuilder: _error,
    );
  }
}
