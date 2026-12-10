import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/deferred_screen.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/models/badge.dart';
import '../../data/models/child.dart';
import '../../data/models/drawing.dart';
import '../../data/models/sentence.dart';
import '../../data/repositories/badge_repository.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/drawing_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/sentence_repository.dart';
import 'album_entries.dart';
import 'album_preview_screen.dart' deferred as preview;
import 'album_widgets.dart';

/// Phrase en français → la même en arabe.
final arabicSentencesProvider = Provider<Map<String, String>>((ref) {
  final sentences = ref.watch(sentencesProvider).value ?? const <Sentence>[];
  return {
    for (final s in sentences)
      if (s.texteAr.isNotEmpty) s.texteFr: s.texteAr,
  };
});

/// La frise de l'enfant actif, ou `null` pendant le chargement. `true` :
/// celle du parent, avec les dessins que l'enfant a enlevés de son frigo.
final albumProvider = Provider.family<List<AlbumDay>?, bool>((ref, parent) {
  final progress = ref.watch(progressProvider).value;
  if (progress == null) return null;
  final drawings = ref.watch(drawingsProvider).value ?? const <Drawing>[];
  return buildAlbum(
    progress: progress,
    drawings: [
      for (final drawing in drawings)
        if (parent || !drawing.offFridge) drawing,
    ],
    earned: ref.watch(childBadgesProvider).value ?? const <ChildBadge>[],
  );
});

/// « Mon album » : les 15 badges, puis la frise illustrée des souvenirs.
/// Le même écran côté enfant et côté parent ([parent]) ; le parent peut
/// aussi en faire un PDF souvenir.
class AlbumScreen extends ConsumerStatefulWidget {
  const AlbumScreen({super.key, this.parent = false});

  final bool parent;

  @override
  ConsumerState<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends ConsumerState<AlbumScreen> {
  @override
  void initState() {
    super.initState();
    // Le parent regarde l'album : ses nouveaux badges sont vus.
    if (widget.parent) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
    }
  }

  void _markSeen() {
    if (!mounted) return;
    final child = ref.read(selectedChildProvider);
    final unseen = ref.read(unseenBadgesProvider);
    if (child == null || unseen.isEmpty) return;
    unawaited(ref.read(badgeRepositoryProvider)?.markSeen(child.id, unseen));
  }

  /// Le parent choisit la période, puis voit l'aperçu du PDF.
  Future<void> _export(Child child) async {
    final months = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'album.export_period'.tr(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final (value, label) in [
              (1, 'album.period.month'.tr()),
              (3, 'album.period.quarter'.tr()),
              (0, 'album.period.all'.tr()),
            ])
              ListTile(
                leading: const Icon(Icons.date_range_outlined),
                title: Text(label),
                onTap: () => Navigator.of(context).pop(value),
              ),
          ],
        ),
      ),
    );
    if (months == null || !mounted) return;
    final now = DateTime.now();
    final from = DateTime(now.year, now.month - months, now.day);
    final days = [
      for (final day in ref.read(albumProvider(true)) ?? const <AlbumDay>[])
        if (months == 0 || !day.day.isBefore(from)) day,
    ];
    if (days.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('album.export_empty'.tr())));
      return;
    }
    final arabic = ref.read(arabicSentencesProvider);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParentSpace(
          child: DeferredScreen(
            load: () => preview.loadLibrary(),
            builder: () => preview.AlbumPreviewScreen(
              child: child,
              days: days,
              arabicSentences: arabic,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    final days = ref.watch(albumProvider(widget.parent));
    final progress = ref.watch(badgeProgressProvider);
    final earned = progress.where((p) => p.earned).length;
    final titleStyle = Theme.of(context).textTheme.titleLarge;

    if (widget.parent) {
      ref.listen(unseenBadgesProvider, (_, _) => _markSeen());
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.parent && child != null
              ? 'album.title_of'.tr(args: [child.firstName])
              : 'album.title'.tr(),
        ),
        actions: [
          if (widget.parent && child != null && (days?.isNotEmpty ?? false))
            IconButton(
              tooltip: 'album.export'.tr(),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => _export(child),
            ),
        ],
      ),
      body: SafeArea(
        child: child == null
            ? EmptyState(
                message: 'album.no_child'.tr(),
                icon: Icons.photo_album_outlined,
              )
            : days == null
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: _Centered(
                      top: 16,
                      child: Text(
                        'album.badges'.tr(
                          args: ['$earned', '${progress.length}'],
                        ),
                        style: titleStyle,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _Centered(
                      child: _BadgeGrid(
                        progress: progress,
                        parent: widget.parent,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: _Centered(
                      top: 24,
                      child: Text('album.memories'.tr(), style: titleStyle),
                    ),
                  ),
                  if (days.isEmpty)
                    SliverToBoxAdapter(
                      child: EmptyState(
                        message: 'album.empty'.tr(),
                        icon: Icons.photo_album_outlined,
                      ),
                    )
                  else
                    SliverList.builder(
                      itemCount: days.length,
                      itemBuilder: (context, index) => _Centered(
                        child: _DayCard(
                          day: days[index],
                          parent: widget.parent,
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
      ),
    );
  }
}

/// Marges, et largeur limitée sur tablette.
class _Centered extends StatelessWidget {
  const _Centered({required this.child, this.top = 0});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, top, 16, 12),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
  }
}

/// Les 15 badges : gagnés en couleur, les autres en gris avec leur compte.
class _BadgeGrid extends ConsumerWidget {
  const _BadgeGrid({required this.progress, required this.parent});

  final List<BadgeProgress> progress;
  final bool parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final language = context.locale.languageCode;
    final textTheme = Theme.of(context).textTheme;

    /// L'enfant entend le badge (ou ce qu'il faut faire) ; le parent lit
    /// ce qu'il faut faire.
    void tap(BadgeProgress p) {
      final hint = p.badge.hint(language);
      if (parent) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(hint)));
        return;
      }
      unawaited(
        ref
            .read(ttsServiceProvider)
            .speak(p.earned ? p.badge.name(language) : hint, language),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 170,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        // La médaille, deux lignes de nom et le compte, même agrandis.
        mainAxisExtent: 128 + MediaQuery.textScalerOf(context).scale(84),
      ),
      itemCount: progress.length,
      itemBuilder: (context, index) {
        final p = progress[index];
        final name = p.badge.name(language);
        final count = '${p.count}/${p.target}';
        return Semantics(
          button: true,
          label: p.earned ? name : '$name. ${p.badge.hint(language)} $count',
          excludeSemantics: true,
          onTap: () => tap(p),
          child: AppCard(
            padding: const EdgeInsets.all(10),
            onTap: () => tap(p),
            child: Column(
              children: [
                BadgeMedal(badge: p.badge, size: 92, earned: p.earned),
                const SizedBox(height: 8),
                Expanded(
                  child: Center(
                    child: Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: textTheme.titleSmall?.copyWith(height: 1.15),
                    ),
                  ),
                ),
                if (!p.earned)
                  Text(
                    count,
                    maxLines: 1,
                    style: textTheme.bodySmall?.copyWith(height: 1.1),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Une journée de la frise.
class _DayCard extends ConsumerWidget {
  const _DayCard({required this.day, required this.parent});

  final AlbumDay day;
  final bool parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final language = context.locale.languageCode;
    final arabic = ref.watch(arabicSentencesProvider);
    final badges = day.of(AlbumKind.badge);
    final drawings = day.of(AlbumKind.drawing);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Le fil de la frise ; doré les jours de badge.
        Padding(
          padding: const EdgeInsetsDirectional.only(top: 20, end: 12),
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: badges.isEmpty ? theme.colorScheme.primary : badgeGold,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Expanded(
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  DateFormat.yMMMMEEEEd(context.locale.toString())
                      .format(day.day),
                  style: theme.textTheme.titleMedium,
                ),
                if (badges.isNotEmpty || drawings.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final entry in badges)
                          if (entry.badge case final badge?)
                            SizedBox(
                              width: 120,
                              child: Column(
                                children: [
                                  BadgeMedal(badge: badge, size: 96),
                                  const SizedBox(height: 6),
                                  Text(
                                    badge.name(language),
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.titleSmall,
                                  ),
                                ],
                              ),
                            ),
                        for (final entry in drawings)
                          if (entry.drawing case final drawing?)
                            _DrawingThumb(drawing: drawing, parent: parent),
                      ],
                    ),
                  ),
                for (final entry in day.entries)
                  if (entry.kind != AlbumKind.badge &&
                      entry.kind != AlbumKind.drawing)
                    _MemoryRow(
                      kind: entry.kind,
                      text: albumText(entry, language, arabicSentences: arabic),
                      speak: !parent,
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Une ligne : phrase, nombre, lettre ou routine. L'enfant la touche pour
/// l'entendre.
class _MemoryRow extends ConsumerWidget {
  const _MemoryRow({
    required this.kind,
    required this.text,
    required this.speak,
  });

  final AlbumKind kind;
  final String text;
  final bool speak;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = albumStyle(kind);
    final language = context.locale.languageCode;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: speak
          ? () => unawaited(ref.read(ttsServiceProvider).speak(text, language))
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(style.icon, size: 30, color: style.color),
            const SizedBox(width: 12),
            Expanded(
              child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un dessin de la frise ; le toucher le montre en grand.
class _DrawingThumb extends ConsumerWidget {
  const _DrawingThumb({required this.drawing, required this.parent});

  final Drawing drawing;
  final bool parent;

  void _open(BuildContext context, WidgetRef ref) {
    final language = context.locale.languageCode;
    final text = drawing.text(language);
    if (!parent && text.isNotEmpty) {
      unawaited(ref.read(ttsServiceProvider).speak(text, language));
    }
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        // Les dessins sont faits sur une page blanche.
        backgroundColor: Colors.white,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).pop(),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: PictogramImage(drawing.image)),
                if (text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(color: const Color(0xFF2E3A46)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = drawing.text(context.locale.languageCode);
    return Semantics(
      button: true,
      label: text.isEmpty ? 'album.drawing'.tr() : text,
      excludeSemantics: true,
      onTap: () => _open(context, ref),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context, ref),
          child: SizedBox(
            width: 150,
            height: 120,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: PictogramImage(drawing.image),
            ),
          ),
        ),
      ),
    );
  }
}
