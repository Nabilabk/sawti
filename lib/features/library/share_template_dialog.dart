import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/pictogram_image.dart';
import '../../data/models/choice_board.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/routine.dart';
import '../../data/models/sentence.dart';
import '../../data/models/shared_template.dart';
import '../../data/models/story.dart';
import '../../data/repositories/template_repository.dart';
import '../communication/sentence_state.dart';

typedef _Draft = ({SharedTemplate template, int skipped});

/// « Partager comme modèle » sur une routine.
Future<void> shareRoutineAsTemplate(
  BuildContext context,
  WidgetRef ref,
  Routine routine,
) {
  return _share(context, ref, (uid, byId) {
    final arabic = context.locale.languageCode == 'ar';
    return SharedTemplate.fromRoutine(
      routine,
      byId,
      auteurId: uid,
      titreFr: arabic ? '' : routine.name,
      titreAr: arabic ? routine.name : '',
    );
  });
}

/// « Partager comme modèle » sur une histoire.
Future<void> shareStoryAsTemplate(
  BuildContext context,
  WidgetRef ref,
  Story story,
) {
  return _share(
    context,
    ref,
    (uid, _) => SharedTemplate.fromStory(story, auteurId: uid),
  );
}

/// « Partager comme modèle » sur une phrase prête.
Future<void> shareSentenceAsTemplate(
  BuildContext context,
  WidgetRef ref,
  Sentence sentence,
) {
  return _share(
    context,
    ref,
    (uid, byId) => SharedTemplate.fromSentence(
      sentence,
      byId.values.toList(),
      auteurId: uid,
    ),
  );
}

/// « Partager comme modèle » sur un tableau « D'abord / Ensuite ».
Future<void> shareFirstThenAsTemplate(
  BuildContext context,
  WidgetRef ref,
  ChoiceBoard board,
) {
  return _share(context, ref, (uid, byId) {
    final first = byId[board.firstId];
    return SharedTemplate.fromFirstThen(
      board,
      byId,
      auteurId: uid,
      titreFr: first?.labelFr ?? '',
      titreAr: first?.labelAr ?? '',
    );
  });
}

Future<void> _share(
  BuildContext context,
  WidgetRef ref,
  _Draft Function(String uid, Map<String, Pictogram> byId) build,
) async {
  final repository = ref.read(templateRepositoryProvider);
  if (repository == null) return;
  final byId = {for (final p in ref.read(allPictogramsProvider)) p.id: p};
  final draft = build(repository.uid, byId);
  final shared = await showDialog<bool>(
    context: context,
    builder: (_) => _ShareTemplateDialog(draft: draft, repository: repository),
  );
  if (shared == true && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('library.share.done'.tr())));
  }
}

/// L'aperçu avant l'envoi : les titres (modifiables), les images, ce qui
/// ne sera pas partagé, et le bouton « Partager ».
class _ShareTemplateDialog extends StatefulWidget {
  const _ShareTemplateDialog({required this.draft, required this.repository});

  final _Draft draft;
  final TemplateRepository repository;

  @override
  State<_ShareTemplateDialog> createState() => _ShareTemplateDialogState();
}

class _ShareTemplateDialogState extends State<_ShareTemplateDialog> {
  late final TextEditingController _fr = TextEditingController(
    text: widget.draft.template.titreFr,
  );
  late final TextEditingController _ar = TextEditingController(
    text: widget.draft.template.titreAr,
  );
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _fr.dispose();
    _ar.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final template = widget.draft.template.withTitles(_fr.text, _ar.text);
    if (!template.isValid) {
      setState(() => _error = 'library.share.title_required'.tr());
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.repository.share(template);
      if (mounted) Navigator.of(context).pop(true);
    } on InvalidTemplateException {
      if (mounted) setState(() => _error = 'library.share.photos_only'.tr());
    } catch (_) {
      if (mounted) setState(() => _error = 'library.share.error'.tr());
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final template = widget.draft.template;
    final skipped = widget.draft.skipped;
    final canShare = template.hasContent;
    final muted = ParentTheme.body(14, color: ParentColors.textMuted);

    return AlertDialog(
      title: Text('library.share.title'.tr()),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!canShare)
                _Notice(
                  icon: Icons.no_photography_outlined,
                  text: 'library.share.photos_only'.tr(),
                )
              else ...[
                Text('library.share.intro'.tr(), style: muted),
                const SizedBox(height: 14),
                TemplateImages(images: template.images, size: 48),
                if (skipped > 0) ...[
                  const SizedBox(height: 12),
                  _Notice(
                    icon: Icons.no_photography_outlined,
                    text: 'library.share.skipped'.tr(args: ['$skipped']),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _fr,
                  maxLength: SharedTemplate.maxTitleLength,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(
                    labelText: 'library.share.title_fr'.tr(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _ar,
                  maxLength: SharedTemplate.maxTitleLength,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: 'library.share.title_ar'.tr(),
                  ),
                ),
              ],
              if (_error != null && canShare) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: ParentTheme.body(14, color: ParentColors.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(false),
          child: Text('common.cancel'.tr()),
        ),
        if (canShare)
          FilledButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.ios_share_rounded, size: 20),
            label: Text('library.share.send'.tr()),
          ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ParentColors.amberSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: ParentColors.amber),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: ParentTheme.body(14, color: ParentColors.amber),
            ),
          ),
        ],
      ),
    );
  }
}

/// Les images d'un modèle sur une ligne qui défile (aperçu et
/// bibliothèque).
class TemplateImages extends StatelessWidget {
  const TemplateImages({super.key, required this.images, this.size = 44});

  final List<String> images;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: images.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) => Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: ParentColors.pictoBackground,
            borderRadius: BorderRadius.circular(10),
          ),
          child: ExcludeSemantics(child: PictogramImage(images[i])),
        ),
      ),
    );
  }
}
