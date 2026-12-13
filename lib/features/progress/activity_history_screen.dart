import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/local/local_cache.dart';
import '../../data/models/progress.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/sync/sync_service.dart';
import '../parent/auth_service.dart';
import 'activity_tile.dart';
import '../../core/widgets/skeleton.dart';

/// Historique complet des activités d'un enfant, page par page
/// (30 activités, puis les 30 suivantes en arrivant en bas), avec un
/// filtre par type.
class ActivityHistoryScreen extends ConsumerStatefulWidget {
  const ActivityHistoryScreen({
    super.key,
    required this.childKey,
    required this.childName,
  });

  final ChildKey childKey;
  final String childName;

  @override
  ConsumerState<ActivityHistoryScreen> createState() =>
      _ActivityHistoryScreenState();
}

class _ActivityHistoryScreenState extends ConsumerState<ActivityHistoryScreen> {
  static const List<String?> _filters = [
    null,
    progressTypeRoutine,
    progressTypeGame,
    progressTypeCounting,
    progressTypeLetters,
    progressTypeSentenceGame,
    progressTypeStory,
    progressTypeBonus,
  ];

  final _scroll = ScrollController();
  final List<Progress> _items = [];
  String? _type;
  bool _loading = false;
  bool _done = false;
  bool _error = false;

  /// Numéro du chargement en cours : un changement de filtre ignore les
  /// pages qui arrivent en retard.
  int _generation = 0;

  ProgressRepository? _repository() {
    final user = ref.read(authStateProvider).value;
    if (user == null) return null;
    return ProgressRepository(
      FirebaseFirestore.instance,
      widget.childKey.parentId.isEmpty ? user.uid : widget.childKey.parentId,
      ref.read(localCacheProvider),
      ref.read(syncServiceProvider),
    );
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) _loadMore();
    });
    _loadMore();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _setFilter(String? type) {
    setState(() {
      _type = type;
      _items.clear();
      _done = false;
      _error = false;
      _loading = false;
      _generation++;
    });
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || _done) return;
    final repository = _repository();
    if (repository == null) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final page = await repository.fetchPage(
        widget.childKey.childId,
        after: _items.isEmpty ? null : _items.last,
        type: _type,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page);
        _done = page.length < ProgressRepository.pageSize;
      });
    } catch (error) {
      debugPrint('Historique des activités : $error');
      if (mounted && generation == _generation) setState(() => _error = true);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('progress.historyTitle'.tr(args: [widget.childName])),
      ),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  for (final type in _filters)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: ChoiceChip(
                        label: Text('progress.filter.${type ?? 'all'}'.tr()),
                        selected: _type == type,
                        onSelected: (_) => _setFilter(type),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _items.isEmpty && !_loading
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error
                                  ? 'progress.loadError'.tr()
                                  : 'progress.noActivities'.tr(),
                              textAlign: TextAlign.center,
                              style: ParentTheme.body(
                                15,
                                color: ParentColors.textMuted,
                              ),
                            ),
                            if (_error)
                              TextButton.icon(
                                onPressed: _loadMore,
                                icon: const Icon(Icons.refresh),
                                label: Text('therapist.retry'.tr()),
                              ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: _scroll,
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: _items.length + 1,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        if (index < _items.length) {
                          return ActivityTile(activity: _items[index]);
                        }
                        if (_loading) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: SkeletonList(),
                          );
                        }
                        if (_error) {
                          return TextButton.icon(
                            onPressed: _loadMore,
                            icon: const Icon(Icons.refresh),
                            label: Text('therapist.retry'.tr()),
                          );
                        }
                        return const SizedBox(height: 16);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ouvre l'historique complet de l'enfant [key].
Future<void> openActivityHistory(
  BuildContext context,
  ChildKey key,
  String childName,
) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ParentSpace(
        child: ActivityHistoryScreen(childKey: key, childName: childName),
      ),
    ),
  );
}
