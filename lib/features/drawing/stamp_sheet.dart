import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../data/child_profile.dart';
import '../../data/models/pictogram.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/pictogram_repository.dart';
import 'drawing_elements.dart';
import 'drawing_tools.dart';

/// Ce que l'enfant a choisi de poser : un tampon (image, et son
/// pictogramme s'il en a un) ou une forme.
typedef StampChoice = ({String? image, String? pictogramId, String? shape});

/// Les onglets de la feuille.
enum StampTab { pictograms, me, shapes }

/// « Que veux-tu poser ? » : ses pictogrammes, son avatar ou sa photo, ou
/// une forme simple à remplir.
Future<StampChoice?> showStampSheet(
  BuildContext context, {
  StampTab initial = StampTab.pictograms,
}) {
  return showModalBottomSheet<StampChoice>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _StampSheet(initial: initial),
  );
}

class _StampSheet extends ConsumerStatefulWidget {
  const _StampSheet({required this.initial});

  final StampTab initial;

  @override
  ConsumerState<_StampSheet> createState() => _StampSheetState();
}

class _StampSheetState extends ConsumerState<_StampSheet> {
  late StampTab _tab = widget.initial;

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(selectedChildProvider);
    final pictograms =
        ref.watch(pictogramsProvider).value ?? const <Pictogram>[];
    final arabic = context.locale.languageCode == 'ar';
    final me = [
      if (child != null && isAvatar(child.avatar))
        (avatarAsset(child.avatar), 'drawing.my_avatar'.tr()),
      if (child != null && child.photo.startsWith('data:'))
        (child.photo, 'drawing.my_photo'.tr()),
    ];

    Widget tile(String label, VoidCallback onTap, Widget content) => Semantics(
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: DrawingColors.background,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF0EBE0), width: 2),
          ),
          child: ExcludeSemantics(child: content),
        ),
      ),
    );

    final List<Widget> items = switch (_tab) {
      StampTab.pictograms => [
        for (final p in pictograms)
          tile(
            arabic ? p.labelAr : p.labelFr,
            () =>
                Navigator.of(context)
                    .pop((image: p.image, pictogramId: p.id, shape: null)),
            PictogramImage(p.image),
          ),
      ],
      StampTab.me => [
        for (final (image, label) in me)
          tile(
            label,
            () =>
                Navigator.of(context)
                    .pop((image: image, pictogramId: null, shape: null)),
            PictogramImage(image),
          ),
      ],
      StampTab.shapes => [
        for (final shape in shapeKinds)
          tile(
            'drawing.shapes.$shape'.tr(),
            () =>
                Navigator.of(context)
                    .pop((image: null, pictogramId: null, shape: shape)),
            CustomPaint(painter: _ShapeIcon(shape)),
          ),
      ],
    };

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.66,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'drawing.stamp_question'.tr(),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tab in StampTab.values)
                    ChoiceChip(
                      label: Text('drawing.stamp_tabs.${tab.name}'.tr()),
                      labelStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      selected: _tab == tab,
                      onSelected: (_) => setState(() => _tab = tab),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'drawing.stamp_empty'.tr(),
                          textAlign: TextAlign.center,
                        ),
                      )
                    : GridView.extent(
                        maxCrossAxisExtent: 100,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        children: items,
                      ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DrawingColors.violetPale,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: DrawingColors.violet,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'drawing.stamp_hint'.tr(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: DrawingColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShapeIcon extends CustomPainter {
  const _ShapeIcon(this.shape);

  final String shape;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * 0.8;
    canvas.drawPath(
      shapePath(
        shape,
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: side,
          height: side,
        ),
      ),
      Paint()
        ..color = DrawingColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ShapeIcon old) => old.shape != shape;
}
