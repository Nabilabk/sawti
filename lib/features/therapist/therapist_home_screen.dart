import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/offline_banner.dart';
import '../../data/models/child.dart';
import '../../data/repositories/notes_repository.dart';
import '../../data/repositories/progress_repository.dart';
import '../../data/repositories/therapist_repository.dart';
import '../parent/auth_service.dart';
import '../parent/delete_account_dialog.dart';
import '../progress/progress_labels.dart';
import 'therapist_child_screen.dart';

/// Accueil du thérapeute : les enfants qu'il suit et le bouton « Saisir
/// un code » pour en rejoindre un nouveau.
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
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text('therapist.title'.tr()),
        actions: [
          IconButton(
            tooltip: 'parent.logout'.tr(),
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authServiceProvider).signOut(),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'deleteAccount') showDeleteAccountDialog(context);
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'deleteAccount',
                child: Text('parent.deleteAccount'.tr()),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _enterCode(context),
        icon: const Icon(Icons.pin_outlined),
        label: Text('therapist.enterCode'.tr()),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 96),
          children: [
            Text(
              profile == null
                  ? 'parent.greeting'.tr()
                  : 'parent.greetingWithName'.tr(args: [profile.name]),
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'therapist.intro'.tr(),
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            ...children.when(
              loading: () => const [Center(child: CircularProgressIndicator())],
              error: (error, _) {
                debugPrint('Liste des enfants du thérapeute : $error');
                // Juste après le déploiement, l'index Firestore se construit
                // encore (quelques minutes) : message plus clair.
                final building =
                    error is FirebaseException &&
                    error.code == 'failed-precondition';
                return [
                  Text(
                    building
                        ? 'therapist.indexBuilding'.tr()
                        : 'therapist.loadError'.tr(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton.icon(
                      onPressed: () =>
                          ref.invalidate(therapistChildrenProvider),
                      icon: const Icon(Icons.refresh),
                      label: Text('therapist.retry'.tr()),
                    ),
                  ),
                ];
              },
              data: (list) => list.isEmpty
                  ? [
                      Text(
                        'therapist.noChildren'.tr(),
                        textAlign: TextAlign.center,
                      ),
                    ]
                  : [for (final child in list) TherapistChildCard(child: child)],
            ),
          ],
        ),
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
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ParentSpace(child: TherapistChildScreen(child: child)),
          ),
        ),
        child: Padding(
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
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(child.firstName, style: textTheme.titleMedium),
                    Text(
                      'therapist.childAge'.tr(args: ['${child.age}']),
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      last == null
                          ? 'therapist.noActivity'.tr()
                          : 'therapist.lastActivity'.tr(
                              args: [
                                activityLabel(last),
                                DateFormat.MMMEd(
                                  locale,
                                ).add_Hm().format(last.date),
                              ],
                            ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                    if (unread > 0)
                      Text(
                        'notes.newBadge'.plural(unread),
                        style: textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$weekStars', style: textTheme.titleLarge),
                      const Icon(Icons.star_rounded, color: Colors.amber),
                    ],
                  ),
                  Text(
                    'therapist.thisWeek'.tr(),
                    style: textTheme.labelSmall,
                  ),
                ],
              ),
            ],
          ),
        ),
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
