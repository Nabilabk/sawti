import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/parent_theme.dart';
import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/voice_player.dart';
import '../../data/models/drawing.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/drawing_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../parent/space/parent_space_widgets.dart';
import '../parent/voice_recorder_sheet.dart';
import 'drawing_print.dart' deferred as drawing_print;
import '../settings/settings_provider.dart';
import 'coloring_pages.dart';
import 'drawing_tools.dart';

/// Le nom d'un dessin : « Dessin libre », la page coloriée ou le dessin
/// guidé.
String drawingTitle(Drawing drawing) => switch (drawing.kind) {
  Drawing.kindColoring => 'drawing.pages.${drawing.page}'.tr(),
  Drawing.kindGuided => 'drawing.guided.${drawing.page}'.tr(),
  _ => 'drawing.free'.tr(),
};

IconData reactionIcon(String reaction) => switch (reaction) {
  Drawing.reactionStar => Icons.star_rounded,
  Drawing.reactionThumb => Icons.thumb_up_rounded,
  _ => Icons.favorite_rounded,
};

Color reactionColor(String reaction) => switch (reaction) {
  Drawing.reactionStar => DrawingColors.star,
  Drawing.reactionThumb => const Color(0xFF3E6F96),
  _ => const Color(0xFFE57373),
};

enum _Filter { all, drawings, coloring, favorites }

/// « Mon frigo », côté enfant : ses dessins aimantés comme sur un frigo,
/// avec leur cadre, son étoile et la réaction de ses parents. Un appui
/// montre le dessin en grand. L'enfant peut enlever un dessin du frigo :
/// l'aimant saute, le dessin bascule et tombe (sans animation si le
/// parent les a coupées). Rien n'est supprimé : le parent le voit
/// toujours et peut le remettre.
class ChildGalleryScreen extends ConsumerStatefulWidget {
  const ChildGalleryScreen({super.key});

  @override
  ConsumerState<ChildGalleryScreen> createState() => _ChildGalleryState();
}

class _ChildGalleryState extends ConsumerState<ChildGalleryScreen>
    with SingleTickerProviderStateMixin {
  _Filter _filter = _Filter.all;

  /// Le dessin qui tombe du frigo, et ceux déjà tombés (cachés tout de
  /// suite, sans attendre la base).
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  String? _leaving;
  final Set<String> _gone = {};

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  void _open(Drawing drawing) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _ChildViewer(id: drawing.id)),
    );
  }

  /// L'enfant touche l'aimant : le dessin tombe du frigo. Le parent le
  /// voit toujours et peut le remettre.
  Future<void> _takeOff(Drawing drawing) async {
    final child = ref.read(selectedChildProvider);
    if (child == null || _leaving != null) return;
    // Enregistré d'abord : même si l'enfant quitte pendant la chute.
    unawaited(
      ref
          .read(drawingRepositoryProvider)
          ?.setOnFridge(child.id, drawing.id, false),
    );
    final animate =
        ref.read(settingsProvider).animationsActives &&
        !MediaQuery.disableAnimationsOf(context);
    if (!animate) {
      setState(() => _gone.add(drawing.id));
      return;
    }
    setState(() => _leaving = drawing.id);
    await _fall.forward(from: 0).orCancel.catchError((_) {});
    if (!mounted) return;
    setState(() {
      _gone.add(drawing.id);
      _leaving = null;
    });
  }

  static const _magnets = [
    Color(0xFFE57373),
    Color(0xFF4DB6AC),
    Color(0xFF9575CD),
    Color(0xFFFFB74D),
  ];
  static const _tilts = [-0.035, 0.035, 0.026, -0.026];

  @override
  Widget build(BuildContext context) {
    final all = [
      for (final d in ref.watch(drawingsProvider).value ?? const <Drawing>[])
        if (!_gone.contains(d.id) && (!d.offFridge || d.id == _leaving)) d,
    ];
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shown = [
      for (final d in all)
        if (switch (_filter) {
          _Filter.all => true,
          _Filter.drawings => !d.isColoring,
          _Filter.coloring => d.isColoring,
          _Filter.favorites => d.favorite,
        })
          d,
    ];
    final columns = MediaQuery.sizeOf(context).width >= 700 ? 3 : 2;

    return Scaffold(
      backgroundColor: dark ? null : const Color(0xFFE9EEF2),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: dark ? scheme.surface : DrawingColors.background,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      RoundToolButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'drawing.back'.tr(),
                        onPressed: () => context.go(AppRoutes.drawing),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'drawing.fridge'.tr(),
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      Text(
                        'drawing.count'.tr(args: ['${all.length}']),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in _Filter.values)
                        ChoiceChip(
                          avatar: f == _Filter.favorites
                              ? const Icon(Icons.star_rounded, size: 20)
                              : null,
                          label: Text('drawing.filters.${f.name}'.tr()),
                          labelStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                          selected: _filter == f,
                          onSelected: (_) => setState(() => _filter = f),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'drawing.gallery_empty'.tr(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 30,
                        crossAxisSpacing: 20,
                      ),
                      itemCount: shown.length,
                      itemBuilder: (context, i) {
                        final drawing = shown[i];
                        final words = drawing.text(context.locale.languageCode);
                        final leaving = drawing.id == _leaving;
                        Widget paper(double t) {
                          // t : 0 = sur le frigo, 1 = tombé. L'aimant
                          // saute d'abord, puis le dessin bascule et tombe.
                          final lift = Curves.easeOut.transform(
                            (t / 0.3).clamp(0.0, 1.0),
                          );
                          final drop = Curves.easeIn.transform(
                            ((t - 0.2) / 0.8).clamp(0.0, 1.0),
                          );
                          final fade = 1 - ((drop - 0.6) / 0.4).clamp(0.0, 1.0);
                          return Opacity(
                            opacity: fade,
                            child: Transform.translate(
                              offset: Offset(0, 640 * drop * drop),
                              child: Transform.rotate(
                                // Le dessin pivote autour d'un coin en
                                // tombant ; sur le frigo, il garde sa
                                // petite inclinaison.
                                alignment: Alignment.topLeft,
                                angle: 0.7 * drop,
                                child: Transform.rotate(
                                  angle: _tilts[i % _tilts.length],
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      // Le dessin commence un peu plus bas :
                                      // l'aimant reste dans la case, donc on
                                      // peut le toucher en entier.
                                      Positioned.fill(
                                        top: 18,
                                        child: FramedDrawing(
                                          image: drawing.image,
                                          frame: drawing.frame,
                                        ),
                                      ),
                                      Positioned(
                                        top: -46 * lift,
                                        left: 0,
                                        right: 0,
                                        height: 40,
                                        child: Center(
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTap: leaving
                                                ? null
                                                : () => _takeOff(drawing),
                                            child: SizedBox(
                                              width: 64,
                                              height: 40,
                                              child: Opacity(
                                                opacity: 1 - lift,
                                                child: Center(
                                                  child: Container(
                                                    width: 24,
                                                    height: 24,
                                                    decoration: BoxDecoration(
                                                      color:
                                                          _magnets[i %
                                                              _magnets.length],
                                                      shape: BoxShape.circle,
                                                      boxShadow: const [
                                                        BoxShadow(
                                                          color: Color(
                                                            0x40000000,
                                                          ),
                                                          blurRadius: 4,
                                                          offset: Offset(0, 2),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (drawing.favorite)
                                        const PositionedDirectional(
                                          start: -6,
                                          top: 30,
                                          child: _RoundBadge(
                                            child: Icon(
                                              Icons.star_rounded,
                                              size: 20,
                                              color: DrawingColors.star,
                                            ),
                                          ),
                                        ),
                                      if (drawing.hasReaction)
                                        PositionedDirectional(
                                          end: -6,
                                          bottom: -8,
                                          child: _RoundBadge(
                                            child: Icon(
                                              drawing.reaction.isEmpty
                                                  ? Icons
                                                        .record_voice_over_rounded
                                                  : reactionIcon(
                                                      drawing.reaction,
                                                    ),
                                              size: 22,
                                              color: drawing.reaction.isEmpty
                                                  ? DrawingColors.violet
                                                  : reactionColor(
                                                      drawing.reaction,
                                                    ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }

                        return Semantics(
                          button: true,
                          customSemanticsActions: leaving
                              ? null
                              : {
                                  CustomSemanticsAction(
                                    label: 'drawing.take_off'.tr(),
                                  ): () => _takeOff(drawing),
                                },
                          label: [
                            words.isEmpty ? drawingTitle(drawing) : words,
                            if (drawing.hasReaction)
                              'drawing.reaction_from_parents'.tr(),
                          ].join(', '),
                          child: GestureDetector(
                            onTap: leaving ? null : () => _open(drawing),
                            child: ExcludeSemantics(
                              child: leaving
                                  ? AnimatedBuilder(
                                      animation: _fall,
                                      builder: (context, _) =>
                                          paper(_fall.value),
                                    )
                                  : paper(0),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundBadge extends StatelessWidget {
  const _RoundBadge({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x2E2D3A45),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

/// Un dessin en grand, côté enfant : écouter ce qu'il montre, mettre son
/// étoile, écouter le mot de ses parents.
class _ChildViewer extends ConsumerWidget {
  const _ChildViewer({required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drawings = ref.watch(drawingsProvider).value ?? const <Drawing>[];
    final drawing = drawings.where((d) => d.id == id).firstOrNull;
    final language = context.locale.languageCode;
    if (drawing == null) {
      return Scaffold(appBar: AppBar());
    }
    final words = drawing.text(language);
    final child = ref.watch(selectedChildProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(drawingTitle(drawing)),
        actions: [
          IconButton(
            tooltip: drawing.favorite
                ? 'drawing.unfavorite'.tr()
                : 'drawing.favorite'.tr(),
            iconSize: 32,
            onPressed: child == null
                ? null
                : () => ref
                      .read(drawingRepositoryProvider)
                      ?.setFavorite(child.id, drawing.id, !drawing.favorite),
            icon: Icon(
              drawing.favorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: DrawingColors.star,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: FramedDrawing(
                    image: drawing.image,
                    frame: drawing.frame,
                    padding: 14,
                  ),
                ),
                const SizedBox(height: 16),
                if (words.isNotEmpty)
                  Card(
                    child: ListTile(
                      title: Text(
                        words,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      trailing: IconButton(
                        tooltip: 'drawing.listen'.tr(),
                        onPressed: () =>
                            ref.read(ttsServiceProvider).speak(words, language),
                        icon: const Icon(Icons.volume_up_rounded),
                      ),
                    ),
                  ),
                if (drawing.hasReaction) ...[
                  const SizedBox(height: 10),
                  Card(
                    child: ListTile(
                      leading: Icon(
                        drawing.reaction.isEmpty
                            ? Icons.favorite_rounded
                            : reactionIcon(drawing.reaction),
                        color: reactionColor(drawing.reaction),
                        size: 32,
                      ),
                      title: Text(
                        'drawing.reaction_from_parents'.tr(),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      trailing: drawing.reactionVoice.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'drawing.listen_parents'.tr(),
                              onPressed: () => ref
                                  .read(voicePlayerProvider)
                                  .play(drawing.reactionVoice),
                              icon: const Icon(Icons.play_circle_rounded),
                              iconSize: 36,
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- parent

/// La galerie côté parent (ou thérapeute, en lecture seule) : le dessin
/// choisi en grand avec ses mots et ce qu'on sait de lui, les réactions à
/// envoyer à l'enfant (cœur, étoile, pouce, un mot avec sa voix), partager,
/// imprimer, supprimer ; les autres dessins par semaine ; l'idée du jour.
class ParentGalleryScreen extends ConsumerStatefulWidget {
  const ParentGalleryScreen({super.key, this.childKey, this.childName});

  /// Un enfant précis (thérapeute) ; `null` : l'enfant actif du parent.
  final ChildKey? childKey;
  final String? childName;

  @override
  ConsumerState<ParentGalleryScreen> createState() => _ParentGalleryState();
}

class _ParentGalleryState extends ConsumerState<ParentGalleryScreen> {
  String? _selectedId;

  bool get _readOnly => widget.childKey != null;

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _react(Drawing drawing, String reaction) async {
    final repository = ref.read(drawingRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    await repository.setReaction(
      child.id,
      drawing.id,
      reaction: drawing.reaction == reaction ? '' : reaction,
    );
  }

  Future<void> _recordVoice(Drawing drawing) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (_) => VoiceRecorderSheet(
        image: drawing.image,
        label: 'drawing.parent.voice_label'.tr(),
        currentAudio: drawing.reactionVoice,
        maxDuration: const Duration(seconds: 10),
        onSave: (audio, mimeType) async {
          final repository = ref.read(drawingRepositoryProvider);
          final child = ref.read(selectedChildProvider);
          if (repository == null || child == null) return;
          await repository.setReaction(
            child.id,
            drawing.id,
            voice: 'data:$mimeType;base64,${base64Encode(audio)}',
          );
        },
        onRemove: () async {
          final repository = ref.read(drawingRepositoryProvider);
          final child = ref.read(selectedChildProvider);
          if (repository == null || child == null) return;
          await repository.setReaction(child.id, drawing.id, voice: '');
        },
      ),
    );
  }

  Future<void> _share(Drawing drawing, String name) async {
    final comma = drawing.image.indexOf(',');
    final mime = drawing.image.substring(5, drawing.image.indexOf(';'));
    final Uint8List bytes = base64Decode(drawing.image.substring(comma + 1));
    final extension = mime == 'image/png' ? 'png' : 'jpg';
    await SharePlus.instance.share(
      ShareParams(
        text: 'drawing.parent.share_text'.tr(args: [name]),
        files: [
          XFile.fromData(
            bytes,
            mimeType: mime,
            name: 'dessin-${drawing.id}.$extension',
          ),
        ],
      ),
    );
  }

  Future<void> _print(Drawing drawing, String name) async {
    try {
      await drawing_print.loadLibrary();
      await drawing_print.printDrawing(
        drawing,
        title: 'drawing.parent.share_text'.tr(args: [name]),
      );
    } catch (_) {
      if (mounted) _message('drawing.parent.print_error'.tr());
    }
  }

  /// Remet sur le frigo de l'enfant un dessin qu'il avait enlevé.
  Future<void> _putBack(Drawing drawing) async {
    final repository = ref.read(drawingRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    await repository.setOnFridge(child.id, drawing.id, true);
    if (mounted) _message('drawing.parent.put_back_done'.tr());
  }

  Future<void> _delete(Drawing drawing) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('drawing.parent.delete_title'.tr()),
        content: Text('drawing.parent.delete_text'.tr()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('common.delete'.tr()),
          ),
        ],
      ),
    );
    final repository = ref.read(drawingRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (ok != true || repository == null || child == null) return;
    await repository.delete(child.id, drawing.id);
    if (mounted) setState(() => _selectedId = null);
  }

  Future<void> _chooseIdea() async {
    final current = ref.read(drawingIdeaProvider).value ?? '';
    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: ParentColors.surface,
      builder: (_) => _IdeaSheet(current: current),
    );
    final repository = ref.read(drawingRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (chosen == null || repository == null || child == null) return;
    await repository.setIdea(child.id, chosen);
    if (mounted) _message('drawing.parent.idea_saved'.tr());
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.childKey;
    final drawings =
        (key == null
                ? ref.watch(drawingsProvider)
                : ref.watch(childDrawingsProvider(key)))
            .value ??
        const <Drawing>[];
    final child = ref.watch(selectedChildProvider);
    final name = widget.childName ?? child?.firstName ?? '';
    final language = context.locale.languageCode;
    final locale = context.locale.toString();
    final monday = weekStart(DateTime.now());
    final thisWeek = drawings.where((d) => !d.createdAt.isBefore(monday));
    final featured =
        drawings.where((d) => d.id == _selectedId).firstOrNull ??
        drawings.firstOrNull;
    final others = [
      for (final d in drawings)
        if (d.id != featured?.id) d,
    ];
    final muted = ParentTheme.body(13.5, color: ParentColors.textMuted);

    return Scaffold(
      appBar: AppBar(),
      body: ParentPage(
        children: [
          PageHeader(
            title: 'drawing.parent.title_of'.tr(args: [name]),
            subtitle: 'drawing.parent.summary'.tr(
              args: ['${thisWeek.length}', '${drawings.length}'],
            ),
          ),
          const SizedBox(height: 16),
          if (featured == null)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                'drawing.parent.empty'.tr(),
                textAlign: TextAlign.center,
                style: ParentTheme.body(15, color: ParentColors.textMuted),
              ),
            )
          else
            ParentCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox.square(
                        dimension: 132,
                        child: FramedDrawing(
                          image: featured.image,
                          frame: featured.frame,
                          padding: 6,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (featured.offFridge) ...[
                              ParentChip(
                                icon: Icons.hide_image_outlined,
                                label: 'drawing.parent.off_fridge'.tr(
                                  args: [name],
                                ),
                                background: ParentColors.amberSoft,
                                foreground: ParentColors.amber,
                              ),
                              const SizedBox(height: 4),
                            ],
                            if (featured.shown && !featured.hasReaction)
                              ParentChip(
                                icon: Icons.favorite_outline,
                                label: 'drawing.parent.shown'.tr(),
                                background: ParentColors.purpleSoft,
                                foreground: ParentColors.purple,
                              ),
                            const SizedBox(height: 4),
                            Text(
                              featured.text(language).isEmpty
                                  ? drawingTitle(featured)
                                  : '« ${featured.text(language)} »',
                              style: ParentTheme.body(
                                15,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                drawingTitle(featured),
                                DateFormat.MMMEd(locale)
                                    .add_Hm()
                                    .format(featured.createdAt),
                                if (featured.durationSeconds >= 60)
                                  'drawing.parent.minutes'.tr(
                                    args: [
                                      '${(featured.durationSeconds / 60).round()}',
                                    ],
                                  ),
                                if (featured.colorCount > 0)
                                  'drawing.parent.colors'.tr(
                                    args: ['${featured.colorCount}'],
                                  ),
                                if (featured.stampCount > 0)
                                  'drawing.parent.stamps'.tr(
                                    args: ['${featured.stampCount}'],
                                  ),
                              ].join(' · '),
                              style: muted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (!_readOnly && featured.offFridge) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => _putBack(featured),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(Icons.image_outlined),
                      label: Text('drawing.parent.put_back'.tr()),
                    ),
                  ],
                  if (!_readOnly) ...[
                    const SizedBox(height: 12),
                    Text('drawing.parent.react'.tr(args: [name]), style: muted),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final reaction in Drawing.reactions) ...[
                          Expanded(
                            child: Semantics(
                              button: true,
                              selected: featured.reaction == reaction,
                              label: 'drawing.reactions.$reaction'.tr(),
                              child: Material(
                                color: featured.reaction == reaction
                                    ? reactionColor(reaction)
                                          .withValues(alpha: 0.16)
                                    : ParentColors.surface,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(
                                    color: featured.reaction == reaction
                                        ? reactionColor(reaction)
                                        : ParentColors.buttonBorder,
                                    width: featured.reaction == reaction
                                        ? 2
                                        : 1,
                                  ),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => _react(featured, reaction),
                                  child: SizedBox(
                                    height: 48,
                                    child: Icon(
                                      reactionIcon(reaction),
                                      color: reactionColor(reaction),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            onPressed: () => _recordVoice(featured),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                            ),
                            icon: Icon(
                              featured.reactionVoice.isEmpty
                                  ? Icons.mic_none_rounded
                                  : Icons.mic_rounded,
                            ),
                            label: Text('drawing.parent.my_voice'.tr()),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _share(featured, name),
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: Text('drawing.parent.share'.tr()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _print(featured, name),
                          icon: const Icon(Icons.print_outlined, size: 18),
                          label: Text('drawing.parent.print'.tr()),
                        ),
                      ),
                      if (!_readOnly) ...[
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: 'common.delete'.tr(),
                          onPressed: () => _delete(featured),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: ParentColors.error,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          if (others.isNotEmpty) ...[
            const SizedBox(height: 20),
            SectionHeader(title: 'drawing.parent.others'.tr()),
            const SizedBox(height: 8),
            GridView.extent(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              maxCrossAxisExtent: 160,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.82,
              children: [
                for (final d in others)
                  ParentCard(
                    padding: const EdgeInsets.all(6),
                    onTap: () => setState(() => _selectedId = d.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: ColoredBox(
                                    color: Colors.white,
                                    child: PictogramImage(d.image),
                                  ),
                                ),
                              ),
                              if (d.offFridge)
                                PositionedDirectional(
                                  start: 2,
                                  top: 2,
                                  child: Tooltip(
                                    message: 'drawing.parent.off_fridge'.tr(
                                      args: [name],
                                    ),
                                    child: const CircleAvatar(
                                      radius: 12,
                                      backgroundColor: ParentColors.amberSoft,
                                      child: Icon(
                                        Icons.hide_image_outlined,
                                        size: 15,
                                        color: ParentColors.amber,
                                      ),
                                    ),
                                  ),
                                ),
                              if (d.hasReaction)
                                PositionedDirectional(
                                  end: 2,
                                  bottom: 2,
                                  child: Icon(
                                    reactionIcon(d.reaction),
                                    size: 18,
                                    color: reactionColor(d.reaction),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${DateFormat.MMMd(locale).format(d.createdAt)} · '
                          '${drawingTitle(d)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ParentTheme.body(
                            12,
                            color: ParentColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (!_readOnly) ...[
            const SizedBox(height: 20),
            ParentCard(
              onTap: _chooseIdea,
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const IconBadge(
                    icon: Icons.lightbulb_outline,
                    background: ParentColors.purpleSoft,
                    foreground: ParentColors.purple,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'drawing.idea_title'.tr(),
                          style: ParentTheme.body(14, weight: FontWeight.w600),
                        ),
                        Text('drawing.parent.idea_hint'.tr(), style: muted),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Choisir l'idée du jour parmi les 10 sujets faciles à dessiner (vide :
/// l'app en propose un nouveau chaque jour).
class _IdeaSheet extends StatelessWidget {
  const _IdeaSheet({required this.current});

  /// L'idée choisie aujourd'hui, ou vide (choix de l'app).
  final String current;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                'drawing.parent.idea_question'.tr(),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).pop(''),
                  icon: Icon(
                    current.isEmpty
                        ? Icons.check_circle_rounded
                        : Icons.autorenew_rounded,
                  ),
                  label: Text('drawing.parent.idea_auto'.tr()),
                ),
              ),
            ),
            Expanded(
              child: GridView.extent(
                maxCrossAxisExtent: 150,
                padding: const EdgeInsets.all(16),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.82,
                children: [
                  for (final page in coloringPages)
                    Semantics(
                      button: true,
                      selected: page.id == current,
                      label: 'drawing.pages.${page.id}'.tr(),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(context).pop(page.id),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: page.id == current
                                  ? ParentColors.purple
                                  : ParentColors.border,
                              width: page.id == current ? 2.5 : 1,
                            ),
                          ),
                          child: ExcludeSemantics(
                            child: Column(
                              children: [
                                Expanded(
                                  child: CustomPaint(
                                    size: Size.infinite,
                                    painter: ColoringThumbnailPainter(page),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'drawing.pages.${page.id}'.tr(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ParentTheme.body(
                                    13,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
