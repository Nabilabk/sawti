import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../data/models/drawing.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/drawing_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import 'drawing_tools.dart';

/// Ce qui sert à « J'ai fini » : l'image et ce qu'on sait du dessin.
class FinishRequest {
  const FinishRequest({
    required this.image,
    required this.kind,
    this.page = '',
    this.seconds = 0,
    this.colorCount = 0,
    this.stampCount = 0,
    this.suggestedPictogramIds = const [],
  });

  final ui.Image image;
  final String kind;
  final String page;
  final int seconds;
  final int colorCount;
  final int stampCount;

  /// Proposés en premier à « C'est quoi, ton dessin ? » (tampons posés,
  /// idée du jour).
  final List<String> suggestedPictogramIds;
}

/// Ouvre « J'ai fini ». Renvoie `true` si le dessin a été enregistré.
Future<bool> openFinish(BuildContext context, FinishRequest request) async {
  final saved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => FinishScreen(request: request)),
  );
  return saved == true;
}

/// La phrase de « C'est quoi, ton dessin ? » : « Mon dessin : une maison
/// et un soleil. »
String drawingSentence(List<Pictogram> pictograms, String language) {
  if (pictograms.isEmpty) return '';
  final words = [
    for (final p in pictograms)
      language == 'ar'
          ? p.labelAr
          : (p.articleFr.isEmpty ? p.labelFr : '${p.articleFr} ${p.labelFr}'),
  ];
  final joined = words.length == 1
      ? words.first
      : language == 'ar'
      ? words.join(' و')
      : '${words.sublist(0, words.length - 1).join(', ')} et ${words.last}';
  return language == 'ar' ? 'رسمي: $joined.' : 'Mon dessin : $joined.';
}

/// « J'ai fini » : bravo calme (1 étoile, sans son ni animation), choisir
/// un cadre, dire avec des pictogrammes ce que montre le dessin, puis le
/// mettre sur son frigo ou le montrer à ses parents.
class FinishScreen extends ConsumerStatefulWidget {
  const FinishScreen({super.key, required this.request});

  final FinishRequest request;

  @override
  ConsumerState<FinishScreen> createState() => _FinishScreenState();
}

class _FinishScreenState extends ConsumerState<FinishScreen> {
  EncodedDrawing? _encoded;
  String _frame = 'or';
  final List<String> _picked = [];
  bool _saving = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _encode();
  }

  Future<void> _encode() async {
    try {
      final encoded = await encodeDrawing(widget.request.image);
      if (mounted) setState(() => _encoded = encoded);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  List<Pictogram> _resolve(List<Pictogram> all) {
    final byId = {for (final p in all) p.id: p};
    return [for (final id in _picked) ?byId[id]];
  }

  Future<void> _pickMore(List<Pictogram> all) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _PictogramSheet(pictograms: all),
    );
    if (chosen != null && !_picked.contains(chosen)) {
      setState(() => _picked.add(chosen));
    }
  }

  Future<void> _save({required bool shown}) async {
    final encoded = _encoded;
    final repository = ref.read(drawingRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (encoded == null || repository == null || child == null) return;
    final all = ref.read(pictogramsProvider).value ?? const <Pictogram>[];
    final words = _resolve(all);
    setState(() => _saving = true);
    try {
      await repository.save(
        childId: child.id,
        bytes: encoded.bytes,
        mimeType: encoded.mimeType,
        kind: widget.request.kind,
        page: widget.request.page,
        details: DrawingDetails(
          frame: _frame,
          pictogramIds: [for (final p in words) p.id],
          textFr: drawingSentence(words, 'fr'),
          textAr: drawingSentence(words, 'ar'),
          shown: shown,
          durationSeconds: widget.request.seconds,
          colorCount: widget.request.colorCount,
          stampCount: widget.request.stampCount,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('drawing.save_error'.tr())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    final theme = Theme.of(context);
    final all = ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
    final byId = {for (final p in all) p.id: p};
    final suggestions = <Pictogram>[
      for (final id in {...widget.request.suggestedPictogramIds, ..._picked})
        ?byId[id],
    ];
    final sentence = drawingSentence(_resolve(all), language);
    final encoded = _encoded;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !_saving,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: 'drawing.star_won'.tr(),
              child: const Icon(
                Icons.star_rounded,
                color: DrawingColors.star,
                size: 34,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'drawing.saved_title'.tr(),
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                Text(
                  'drawing.star_won'.tr(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Center(
                  child: SizedBox.square(
                    dimension: 260,
                    child: encoded == null
                        ? Center(
                            child: _failed
                                ? Text('drawing.save_error'.tr())
                                : const CircularProgressIndicator(),
                          )
                        : FramedDrawing(
                            image: MemoryImage(encoded.bytes),
                            frame: _frame,
                            padding: 14,
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'drawing.frame_question'.tr(),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final f in drawingFrames)
                      Semantics(
                        button: true,
                        selected: _frame == f.id,
                        label: 'drawing.frames.${f.id.isEmpty ? 'none' : f.id}'
                            .tr(),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() => _frame = f.id),
                          child: Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: f.fill,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: _frame == f.id
                                    ? DrawingColors.violet
                                    : const Color(0xFFE8E1D3),
                                width: _frame == f.id ? 3 : 2,
                              ),
                            ),
                            child: f.id.isEmpty
                                ? const Icon(
                                    Icons.block_rounded,
                                    color: DrawingColors.muted,
                                  )
                                : Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: f.edge,
                                          width: 4,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'drawing.what_question'.tr(),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in suggestions)
                      FilterChip(
                        avatar: SizedBox.square(
                          dimension: 32,
                          child: ExcludeSemantics(
                            child: PictogramImage(p.image),
                          ),
                        ),
                        label: Text(language == 'ar' ? p.labelAr : p.labelFr),
                        labelStyle: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                        padding: const EdgeInsets.all(6),
                        selected: _picked.contains(p.id),
                        onSelected: (on) => setState(
                          () => on ? _picked.add(p.id) : _picked.remove(p.id),
                        ),
                      ),
                    IconButton.outlined(
                      tooltip: 'drawing.more_pictograms'.tr(),
                      onPressed: all.isEmpty ? null : () => _pickMore(all),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                if (sentence.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        16,
                        6,
                        6,
                        6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              sentence,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'drawing.listen'.tr(),
                            iconSize: 28,
                            onPressed: () => ref
                                .read(ttsServiceProvider)
                                .speak(sentence, language),
                            icon: const Icon(Icons.volume_up_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: encoded == null || _saving
                      ? null
                      : () => _save(shown: false),
                  style: FilledButton.styleFrom(
                    backgroundColor: DrawingColors.violet,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(60),
                    textStyle: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: Text('drawing.put_on_fridge'.tr()),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: encoded == null || _saving
                      ? null
                      : () => _save(shown: true),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    textStyle: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: const Icon(Icons.favorite_outline_rounded),
                  label: Text('drawing.show_parents'.tr()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Choisir un autre pictogramme de l'enfant pour dire ce que montre le
/// dessin.
class _PictogramSheet extends StatelessWidget {
  const _PictogramSheet({required this.pictograms});

  final List<Pictogram> pictograms;

  @override
  Widget build(BuildContext context) {
    final arabic = context.locale.languageCode == 'ar';
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: GridView.extent(
          maxCrossAxisExtent: 110,
          padding: const EdgeInsets.all(16),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: [
            for (final p in pictograms)
              Semantics(
                button: true,
                label: arabic ? p.labelAr : p.labelFr,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).pop(p.id),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ExcludeSemantics(child: PictogramImage(p.image)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
