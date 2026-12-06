import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/child_repository.dart';
import '../settings/settings_provider.dart';
import 'drawing_elements.dart';

/// Un dessin libre pas fini, gardé sur l'appareil (« Continue ton
/// dessin ») : ses éléments, sa feuille et le temps déjà passé.
class DrawingDraft {
  const DrawingDraft({
    required this.elements,
    this.paper = Paper.white,
    this.seconds = 0,
  });

  final List<DrawElement> elements;
  final Paper paper;
  final int seconds;

  bool get isEmpty => elements.isEmpty;

  String encode() => jsonEncode({
    'v': 1,
    'papier': paper.name,
    'secondes': seconds,
    'elements': [for (final e in elements) e.toJson()],
  });

  static DrawingDraft? decode(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      final map = jsonDecode(text) as Map<String, dynamic>;
      final elements = [
        for (final e in map['elements'] as List? ?? const [])
          ?DrawElement.fromJson(e as Map),
      ];
      if (elements.isEmpty) return null;
      return DrawingDraft(
        elements: elements,
        paper: Paper.fromName(map['papier'] as String?),
        seconds: (map['secondes'] as num?)?.toInt() ?? 0,
      );
    } catch (error) {
      debugPrint('Brouillon de dessin illisible : $error');
      return null;
    }
  }
}

String _draftKey(String childId) => 'drawing.draft.$childId';

/// Le brouillon de l'enfant actif, et de quoi le garder ou l'effacer.
class DraftNotifier extends Notifier<DrawingDraft?> {
  String? get _childId => ref.read(selectedChildProvider)?.id;

  @override
  DrawingDraft? build() {
    final childId = ref.watch(selectedChildProvider.select((c) => c?.id));
    if (childId == null) return null;
    return DrawingDraft.decode(
      ref.read(sharedPreferencesProvider).getString(_draftKey(childId)),
    );
  }

  void save(DrawingDraft draft) {
    final childId = _childId;
    if (childId == null) return;
    if (draft.isEmpty) return clear();
    ref
        .read(sharedPreferencesProvider)
        .setString(_draftKey(childId), draft.encode());
    state = draft;
  }

  void clear() {
    final childId = _childId;
    if (childId != null) {
      ref.read(sharedPreferencesProvider).remove(_draftKey(childId));
    }
    state = null;
  }
}

final drawingDraftProvider = NotifierProvider<DraftNotifier, DrawingDraft?>(
  DraftNotifier.new,
);

/// Un coloriage pas fini, gardé sur l'appareil (« Continue ton
/// coloriage ») : la page, l'image en PNG (quelques dizaines de Ko, les
/// couleurs sont unies) et le temps déjà passé. Un seul à la fois.
class ColoringDraft {
  const ColoringDraft({
    required this.page,
    required this.png,
    this.seconds = 0,
  });

  final String page;
  final Uint8List png;
  final int seconds;

  String encode() => jsonEncode({
    'v': 1,
    'page': page,
    'png': base64Encode(png),
    'secondes': seconds,
  });

  static ColoringDraft? decode(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      final map = jsonDecode(text) as Map<String, dynamic>;
      final page = map['page'] as String? ?? '';
      final png = base64Decode(map['png'] as String? ?? '');
      if (page.isEmpty || png.isEmpty) return null;
      return ColoringDraft(
        page: page,
        png: png,
        seconds: (map['secondes'] as num?)?.toInt() ?? 0,
      );
    } catch (error) {
      debugPrint('Coloriage gardé illisible : $error');
      return null;
    }
  }
}

String _coloringKey(String childId) => 'drawing.coloring_draft.$childId';

/// Le coloriage pas fini de l'enfant actif.
class ColoringDraftNotifier extends Notifier<ColoringDraft?> {
  String? get _childId => ref.read(selectedChildProvider)?.id;

  @override
  ColoringDraft? build() {
    final childId = ref.watch(selectedChildProvider.select((c) => c?.id));
    if (childId == null) return null;
    return ColoringDraft.decode(
      ref.read(sharedPreferencesProvider).getString(_coloringKey(childId)),
    );
  }

  void save(ColoringDraft draft) {
    final childId = _childId;
    if (childId == null) return;
    ref
        .read(sharedPreferencesProvider)
        .setString(_coloringKey(childId), draft.encode());
    state = draft;
  }

  /// Efface le coloriage gardé s'il est sur la page [page].
  void clearPage(String page) {
    if (state?.page != page) return;
    final childId = _childId;
    if (childId != null) {
      ref.read(sharedPreferencesProvider).remove(_coloringKey(childId));
    }
    state = null;
  }
}

final coloringDraftProvider =
    NotifierProvider<ColoringDraftNotifier, ColoringDraft?>(
      ColoringDraftNotifier.new,
    );
