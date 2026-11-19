import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/pictogram_image.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/arasaac_service.dart';
import '../../../data/models/pictogram.dart';
import '../../../data/repositories/pictogram_repository.dart';
import '../../parent/add_pictogram_screen.dart';

/// Choix de l'image d'une page : recherche ARASAAC, pictogrammes de
/// l'enfant ou photo. Renvoie l'image (adresse `https://`, chemin
/// `assets/` ou photo `data:image/...;base64,...`), ou `null`.
Future<String?> showStoryImagePicker(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const _StoryImagePicker(),
  );
}

class _StoryImagePicker extends StatelessWidget {
  const _StoryImagePicker();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: DefaultTabController(
          length: 3,
          child: Column(
            children: [
              Text(
                'stories.editor.choose_image'.tr(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TabBar(
                tabs: [
                  Tab(text: 'stories.image.arasaac'.tr()),
                  Tab(text: 'stories.image.pictograms'.tr()),
                  Tab(text: 'stories.image.photo'.tr()),
                ],
              ),
              const Expanded(
                child: TabBarView(
                  children: [_ArasaacTab(), _PictogramsTab(), _PhotoTab()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une grille d'images à toucher.
class _ImageGrid extends StatelessWidget {
  const _ImageGrid({required this.images});

  final List<({String image, String label})> images;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 140,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: images.length,
      itemBuilder: (context, index) {
        final item = images[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).pop(item.image),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Expanded(child: PictogramImage(item.image)),
                  const SizedBox(height: 4),
                  Text(
                    item.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ArasaacTab extends ConsumerStatefulWidget {
  const _ArasaacTab();

  @override
  ConsumerState<_ArasaacTab> createState() => _ArasaacTabState();
}

class _ArasaacTabState extends ConsumerState<_ArasaacTab> {
  final _controller = TextEditingController();
  Future<List<ArasaacResult>>? _future;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() {
    final word = _controller.text.trim();
    if (word.isEmpty) return;
    FocusScope.of(context).unfocus();
    final language = context.locale.languageCode;
    setState(() {
      _future = ref.read(arasaacServiceProvider).search(word, language);
    });
  }

  @override
  Widget build(BuildContext context) {
    final future = _future;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    hintText: 'stories.image.search_hint'.tr(),
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _search,
                child: Text('stories.image.search'.tr()),
              ),
            ],
          ),
        ),
        Expanded(
          child: future == null
              ? EmptyState(
                  message: 'stories.image.search_intro'.tr(),
                  icon: Icons.image_search,
                )
              : FutureBuilder<List<ArasaacResult>>(
                  future: future,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snapshot.hasError) {
                      return EmptyState(
                        message: snapshot.error is ArasaacOfflineException
                            ? 'stories.image.offline'.tr()
                            : 'stories.image.search_error'.tr(),
                        icon: Icons.cloud_off,
                      );
                    }
                    final results = snapshot.data ?? const [];
                    if (results.isEmpty) {
                      return EmptyState(
                        message: 'stories.image.no_results'.tr(),
                        icon: Icons.image_not_supported_outlined,
                      );
                    }
                    return _ImageGrid(
                      images: [
                        for (final result in results.take(40))
                          (image: result.imageUrl, label: result.keyword),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PictogramsTab extends ConsumerWidget {
  const _PictogramsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pictograms =
        ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
    final arabic = context.locale.languageCode == 'ar';
    if (pictograms.isEmpty) {
      return EmptyState(
        message: 'stories.image.no_pictograms'.tr(),
        icon: Icons.grid_view,
      );
    }
    return _ImageGrid(
      images: [
        for (final pictogram in pictograms)
          (
            image: pictogram.image,
            label: arabic ? pictogram.labelAr : pictogram.labelFr,
          ),
      ],
    );
  }
}

class _PhotoTab extends StatefulWidget {
  const _PhotoTab();

  @override
  State<_PhotoTab> createState() => _PhotoTabState();
}

class _PhotoTabState extends State<_PhotoTab> {
  bool _loading = false;

  /// Comme pour les pictogrammes : photo réduite et compressée tout de
  /// suite, puis rangée dans le document (`data:`), pour marcher hors
  /// ligne sans Firebase Storage.
  Future<void> _pick(ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: AddPictogramScreen.maxPhotoSize,
        maxHeight: AddPictogramScreen.maxPhotoSize,
        imageQuality: 70,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > PictogramRepository.maxPhotoBytes) {
        messenger.showSnackBar(
          SnackBar(content: Text('stories.image.photo_too_large'.tr())),
        );
        return;
      }
      final mime = file.mimeType ?? 'image/jpeg';
      Navigator.of(context).pop('data:$mime;base64,${base64Encode(bytes)}');
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text('stories.image.photo_error'.tr())),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: _loading
          ? const CircularProgressIndicator()
          : Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text('stories.image.gallery'.tr()),
                ),
                OutlinedButton.icon(
                  onPressed: () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text('stories.image.camera'.tr()),
                ),
              ],
            ),
    );
  }
}
