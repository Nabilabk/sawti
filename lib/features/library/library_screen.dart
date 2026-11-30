import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/models/shared_template.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import '../../data/repositories/template_repository.dart';
import '../parent/space/parent_space_widgets.dart';
import 'share_template_dialog.dart';

/// Espace parent, « Bibliothèque » : les modèles partagés par les autres
/// familles, un onglet par sorte, triés par popularité ou par date, 20 par
/// page. « Ajouter à mon enfant » en fait une copie modifiable.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  TemplateSort _sort = TemplateSort.popular;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: TemplateType.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text('library.title'.tr()),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final type in TemplateType.values)
                Tab(text: 'library.tabs.${type.id}'.tr()),
            ],
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: SegmentedButton<TemplateSort>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: TemplateSort.popular,
                      icon: const Icon(Icons.trending_up_rounded),
                      label: Text('library.sort.popular'.tr()),
                    ),
                    ButtonSegment(
                      value: TemplateSort.recent,
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text('library.sort.recent'.tr()),
                    ),
                  ],
                  selected: {_sort},
                  onSelectionChanged: (s) => setState(() => _sort = s.first),
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final type in TemplateType.values)
                    _TemplateList(
                      key: ValueKey('${type.id}-${_sort.name}'),
                      type: type,
                      sort: _sort,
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

/// Les modèles d'une sorte, page par page.
class _TemplateList extends ConsumerStatefulWidget {
  const _TemplateList({super.key, required this.type, required this.sort});

  final TemplateType type;
  final TemplateSort sort;

  @override
  ConsumerState<_TemplateList> createState() => _TemplateListState();
}

class _TemplateListState extends ConsumerState<_TemplateList>
    with AutomaticKeepAliveClientMixin {
  final List<SharedTemplate> _items = [];
  DocumentSnapshot<Map<String, dynamic>>? _cursor;
  bool _hasMore = true;
  bool _loading = false;
  bool _failed = false;

  /// Le modèle en cours d'ajout ou de signalement.
  String? _busy;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore() async {
    final repository = ref.read(templateRepositoryProvider);
    if (repository == null || _loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final page = await repository.fetchPage(
        widget.type,
        widget.sort,
        after: _cursor,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _cursor = page.cursor;
        _hasMore = page.hasMore;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _items.clear();
      _cursor = null;
      _hasMore = true;
    });
    await _loadMore();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _replace(SharedTemplate template, SharedTemplate? by) {
    final index = _items.indexWhere((t) => t.id == template.id);
    if (index == -1) return;
    setState(() {
      if (by == null) {
        _items.removeAt(index);
      } else {
        _items[index] = by;
      }
    });
  }

  Future<void> _add(SharedTemplate template) async {
    final repository = ref.read(templateRepositoryProvider);
    final child = ref.read(selectedChildProvider);
    if (repository == null || child == null) return;
    final language = context.locale.languageCode;
    final known = <String>{
      for (final p in ref.read(pictogramsProvider).value ?? const <Pictogram>[])
        p.id,
    };
    setState(() => _busy = template.id);
    try {
      await repository.addToChild(
        template,
        childId: child.id,
        knownPictogramIds: known,
        routineName: template.titre(language),
      );
      _replace(template, template.usedOnceMore());
      _message(
        'library.added'.tr(args: [template.titre(language), child.firstName]),
      );
    } catch (_) {
      _message('library.add_error'.tr());
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<bool> _confirm(String title, String text, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('common.cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ParentColors.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _report(SharedTemplate template) async {
    final repository = ref.read(templateRepositoryProvider);
    if (repository == null) return;
    final ok = await _confirm(
      'library.report_title'.tr(),
      'library.report_text'.tr(),
      'library.report'.tr(),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = template.id);
    try {
      final reported = await repository.report(template);
      // Signalé (ou déjà signalé) : il n'est plus proposé à ce parent.
      _replace(template, null);
      _message(
        reported ? 'library.reported'.tr() : 'library.already_reported'.tr(),
      );
    } catch (_) {
      _message('library.action_error'.tr());
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _delete(SharedTemplate template) async {
    final repository = ref.read(templateRepositoryProvider);
    if (repository == null) return;
    final ok = await _confirm(
      'library.delete_title'.tr(
        args: [template.titre(context.locale.languageCode)],
      ),
      'library.delete_text'.tr(),
      'library.delete'.tr(),
    );
    if (!ok || !mounted) return;
    setState(() => _busy = template.id);
    try {
      await repository.delete(template);
      _replace(template, null);
      _message('library.deleted'.tr());
    } catch (_) {
      _message('library.action_error'.tr());
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final uid = ref.watch(templateRepositoryProvider)?.uid;
    final child = ref.watch(selectedChildProvider);
    final muted = ParentTheme.body(15, color: ParentColors.textMuted);

    final Widget? status;
    if (_loading && _items.isEmpty) {
      status = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_failed) {
      status = Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              'library.load_error'.tr(),
              textAlign: TextAlign.center,
              style: muted,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _loadMore,
              icon: const Icon(Icons.refresh),
              label: Text('library.retry'.tr()),
            ),
          ],
        ),
      );
    } else if (_items.isEmpty) {
      status = Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'library.empty'.tr(),
          textAlign: TextAlign.center,
          style: muted,
        ),
      );
    } else if (_hasMore) {
      status = Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: _loading
              ? const CircularProgressIndicator()
              : OutlinedButton(
                  onPressed: _loadMore,
                  child: Text('library.more'.tr()),
                ),
        ),
      );
    } else {
      status = null;
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (child == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text('library.no_child'.tr(), style: muted),
                ),
              for (final template in _items) ...[
                _TemplateCard(
                  template: template,
                  mine: template.auteurId == uid,
                  childName: child?.firstName,
                  busy: _busy == template.id,
                  onAdd: () => _add(template),
                  onReport: () => _report(template),
                  onDelete: () => _delete(template),
                ),
                const SizedBox(height: 12),
              ],
              ?status,
            ],
          ),
        ),
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({
    required this.template,
    required this.mine,
    required this.childName,
    required this.busy,
    required this.onAdd,
    required this.onReport,
    required this.onDelete,
  });

  final SharedTemplate template;
  final bool mine;

  /// Prénom de l'enfant actif, `null` s'il n'y en a pas.
  final String? childName;
  final bool busy;
  final VoidCallback onAdd;
  final VoidCallback onReport;
  final VoidCallback onDelete;

  String _details() {
    final count = '${template.size}';
    final moment = template.contenu['moment'];
    return switch (template.type) {
      TemplateType.routine =>
        routineMoments.containsKey(moment)
            ? '${momentLabel(moment as String)} · '
                  '${'library.steps'.tr(args: [count])}'
            : 'library.steps'.tr(args: [count]),
      TemplateType.story => 'library.pages'.tr(args: [count]),
      TemplateType.sentence => 'library.words'.tr(args: [count]),
      TemplateType.firstThen => 'library.rewards'.tr(
        args: ['${template.size - 1}'],
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final language = context.locale.languageCode;
    return ParentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.titre(language),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: ParentTheme.body(16, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _details(),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (mine)
                ParentChip(
                  icon: Icons.person_outline,
                  label: 'library.mine'.tr(),
                  background: ParentColors.purpleSoft,
                  foreground: ParentColors.purple,
                ),
            ],
          ),
          const SizedBox(height: 12),
          TemplateImages(images: template.images),
          const SizedBox(height: 8),
          const Divider(),
          Row(
            children: [
              ParentChip(
                icon: Icons.download_done_rounded,
                label: 'library.uses'.tr(args: ['${template.utilisations}']),
                background: ParentColors.pictoBackground,
                foreground: ParentColors.textMuted,
              ),
              const Spacer(),
              Flexible(
                flex: 4,
                child: FilledButton.icon(
                  onPressed: childName == null || busy ? null : onAdd,
                  icon: busy
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add, size: 20),
                  label: Text(
                    childName == null
                        ? 'library.add_short'.tr()
                        : 'library.add'.tr(args: [childName!]),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'space.more'.tr(),
                icon: const Icon(Icons.more_vert),
                enabled: !busy,
                onSelected: (_) => mine ? onDelete() : onReport(),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: mine ? 'delete' : 'report',
                    child: Text(
                      mine ? 'library.delete'.tr() : 'library.report'.tr(),
                      style: const TextStyle(color: ParentColors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
