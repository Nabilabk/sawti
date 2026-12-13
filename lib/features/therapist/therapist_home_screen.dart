import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/models/child.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import '../parent/auth_service.dart';
import '../parent/delete_account_dialog.dart';
import '../parent/space/parent_space_widgets.dart';
import '../progress/progress_labels.dart';
import 'therapist_child_screen.dart';
import 'week_compare.dart';
import '../../core/widgets/skeleton.dart';

/// Accueil du thérapeute, dans le style de l'espace parent : salutation,
/// chiffres (enfants suivis, notes non lues), la carte de chaque enfant et
/// le bouton « Saisir un code » pour en rejoindre un nouveau.
class TherapistHomeScreen extends ConsumerWidget {
  const TherapistHomeScreen({super.key});

  Future<void> _enterCode(BuildContext context) async {
    final childName = await showDialog<String>(
      context: context,
      builder: (context) => const _JoinCodeDialog(),
    );
    if (childName != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('therapist.joined'.tr(args: [childName]))),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentParentProvider).value;
    final children = ref.watch(therapistChildrenProvider);
    final list = children.value ?? const <Child>[];
    final unreadTotal = list.fold(
      0,
      (total, child) =>
          total +
          ref.watch(
            unreadNotesCountProvider((
              parentId: child.parentId,
              childId: child.id,
            )),
          ),
    );
    final textTheme = Theme.of(context).textTheme;
    final name = profile?.name.trim() ?? '';

    return Scaffold(
      floatingActionButton: list.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _enterCode(context),
              icon: const Icon(Icons.pin_outlined),
              label: Text('therapist.enterCode'.tr()),
            ),
      body: ParentPage(
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.medical_services_outlined,
                size: 36,
                background: ParentColors.greenSoft,
                foreground: ParentColors.green,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'therapist.title'.tr(),
                  style: ParentTheme.body(15, weight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: 'parent.logout'.tr(),
                icon: const Icon(Icons.logout),
                onPressed: () => ref.read(authServiceProvider).signOut(),
              ),
              PopupMenuButton<String>(
                tooltip: 'space.more'.tr(),
                onSelected: (value) {
                  if (value == 'deleteAccount') {
                    showDeleteAccountDialog(context);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'deleteAccount',
                    child: Text(
                      'parent.deleteAccount'.tr(),
                      style: const TextStyle(color: ParentColors.error),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            name.isEmpty
                ? 'space.greetingNoName'.tr()
                : 'space.greeting'.tr(args: [name]),
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'therapist.homeSubtitle'.tr(),
            style: ParentTheme.body(15, color: ParentColors.textMuted),
          ),
          const SizedBox(height: 20),
          if (list.isNotEmpty) ...[
            Row(
              children: [
                Expanded(
                  child: _Kpi(
                    icon: Icons.child_care_outlined,
                    value: '${list.length}',
                    label: 'therapist.childrenFollowed'.tr(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Kpi(
                    icon: Icons.forum_outlined,
                    value: '$unreadTotal',
                    label: 'therapist.unreadNotes'.tr(),
                    background: ParentColors.purpleSoft,
                    foreground: ParentColors.purple,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SectionHeader(title: 'therapist.myChildren'.tr()),
            const SizedBox(height: 10),
          ],
          ...children.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(32),
                child: SkeletonList(),
              ),
            ],
            error: (error, _) {
              debugPrint('Liste des enfants du thérapeute : $error');
              // Juste après le déploiement, l'index Firestore se construit
              // encore (quelques minutes) : message plus clair.
              final building =
                  error is FirebaseException &&
                  error.code == 'failed-precondition';
              return [
                ParentCard(
                  child: Column(
                    children: [
                      Text(
                        building
                            ? 'therapist.indexBuilding'.tr()
                            : 'therapist.loadError'.tr(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () =>
                            ref.invalidate(therapistChildrenProvider),
                        icon: const Icon(Icons.refresh),
                        label: Text('therapist.retry'.tr()),
                      ),
                    ],
                  ),
                ),
              ];
            },
            data: (list) => list.isEmpty
                ? [_EmptyCard(onEnterCode: () => _enterCode(context))]
                : [
                    for (final child in list) ...[
                      TherapistChildCard(child: child),
                      const SizedBox(height: 10),
                    ],
                    // Place pour le bouton « Saisir un code ».
                    const SizedBox(height: 72),
                  ],
          ),
        ],
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.icon,
    required this.value,
    required this.label,
    this.background = ParentColors.accentSoft,
    this.foreground = ParentColors.ink,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBadge(
            icon: icon,
            size: 38,
            background: background,
            foreground: foreground,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: ParentTheme.display(22)),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(
                    12.5,
                    color: ParentColors.textMuted,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Aucun enfant encore : explication et bouton « Saisir un code ».
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.onEnterCode});

  final VoidCallback onEnterCode;

  @override
  Widget build(BuildContext context) {
    return ParentCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const IconBadge(icon: Icons.pin_outlined, size: 56),
          const SizedBox(height: 16),
          Text(
            'therapist.emptyTitle'.tr(),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'therapist.intro'.tr(),
            textAlign: TextAlign.center,
            style: ParentTheme.body(15, color: ParentColors.textMuted),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onEnterCode,
            icon: const Icon(Icons.pin_outlined),
            label: Text('therapist.enterCode'.tr()),
          ),
        ],
      ),
    );
  }
}

/// Un enfant suivi : avatar, prénom, âge, dernière activité, étoiles de la
/// semaine et pastille « nouvelle note ».
class TherapistChildCard extends ConsumerWidget {
  const TherapistChildCard({super.key, required this.child});

  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ChildKey key = (parentId: child.parentId, childId: child.id);
    final all = ref.watch(childProgressProvider(key)).value ?? const [];
    final unread = ref.watch(unreadNotesCountProvider(key));
    final weekStars = ProgressStats.forWeek(
      all,
      weekStart(DateTime.now()),
    ).weekStars;
    final last = all.isEmpty ? null : ProgressStats.latest(all, count: 1).first;
    final locale = context.locale.toString();

    return ParentCard(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ParentSpace(child: TherapistChildScreen(child: child)),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Badge(
            isLabelVisible: unread > 0,
            label: Text('$unread'),
            child: ChildAvatar(
              firstName: child.firstName,
              photo: child.photo,
              avatar: child.avatar,
              radius: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  child.firstName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(17, weight: FontWeight.w600),
                ),
                Text(
                  'therapist.childAge'.tr(args: ['${child.age}']),
                  style: ParentTheme.body(13, color: ParentColors.textMuted),
                ),
                const SizedBox(height: 4),
                Text(
                  last == null
                      ? 'therapist.noActivity'.tr()
                      : 'therapist.lastActivity'.tr(
                          args: [
                            activityLabel(last),
                            DateFormat.MMMEd(locale).add_Hm().format(last.date),
                          ],
                        ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: ParentTheme.body(12.5, color: ParentColors.textMuted),
                ),
                const SizedBox(height: 6),
                WeekCompareRow(all: all),
                if (unread > 0) ...[
                  const SizedBox(height: 6),
                  ParentChip(
                    icon: Icons.forum_outlined,
                    label: 'notes.newBadge'.plural(unread),
                    background: ParentColors.purpleSoft,
                    foreground: ParentColors.purple,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$weekStars', style: ParentTheme.display(20)),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.star_rounded,
                    color: ParentColors.star,
                    size: 22,
                  ),
                ],
              ),
              SizedBox(
                width: 76,
                child: Text(
                  'therapist.thisWeek'.tr(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: ParentTheme.body(11.5, color: ParentColors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right, color: ParentColors.textMuted),
        ],
      ),
    );
  }
}

/// Saisie du code à 6 chiffres donné par le parent. Renvoie le prénom de
/// l'enfant rejoint.
class _JoinCodeDialog extends ConsumerStatefulWidget {
  const _JoinCodeDialog();

  @override
  ConsumerState<_JoinCodeDialog> createState() => _JoinCodeDialogState();
}

class _JoinCodeDialogState extends ConsumerState<_JoinCodeDialog> {
  final _code = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final repository = ref.read(therapistRepositoryProvider);
    if (repository == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final childName = await repository.joinWithCode(_code.text);
      if (mounted) Navigator.of(context).pop(childName);
    } on InvitationException catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.messageKey.tr();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('therapist.enterCode'.tr()),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('therapist.enterCodeHelp'.tr()),
          const SizedBox(height: 16),
          TextField(
            controller: _code,
            enabled: !_loading,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(letterSpacing: 8),
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              hintText: '000000',
              errorText: _error,
              counterText: '',
            ),
            onSubmitted: (_) => _join(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
          child: Text('common.cancel'.tr()),
        ),
        FilledButton(
          onPressed: _loading ? null : _join,
          child: _loading
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('therapist.join'.tr()),
        ),
      ],
    );
  }
}
