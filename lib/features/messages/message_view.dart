import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../core/pictogram_image.dart';
import '../../core/widgets/picto_label.dart';
import '../../data/models/pictogram.dart';
import '../../data/models/visual_message.dart';

/// Les images et les voix des pictogrammes d'un message : ceux de
/// l'enfant ([own]) d'abord (sa photo, la voix de son parent), sinon la
/// copie rangée dans le message.
List<({MessagePicto picto, String image, String voice})> resolvePictos(
  List<MessagePicto> pictos,
  List<Pictogram> own,
) {
  final byId = {for (final p in own) p.id: p};
  return [
    for (final picto in pictos)
      (
        picto: picto,
        image: byId[picto.id]?.image ?? picto.image,
        voice: byId[picto.id]?.audioUrl ?? '',
      ),
  ];
}

/// Le message tel que l'enfant le voit : ses pictogrammes, puis la phrase.
/// Aussi l'aperçu du parent avant l'envoi.
class MessageContent extends StatelessWidget {
  const MessageContent({
    super.key,
    required this.pictos,
    required this.own,
    required this.text,
    required this.language,
    this.pictoSize = 130,
    this.textStyle,
  });

  final List<MessagePicto> pictos;

  /// Les pictogrammes de l'enfant (photos et voix).
  final List<Pictogram> own;
  final String text;
  final String language;
  final double pictoSize;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final item in resolvePictos(pictos, own))
              Semantics(
                label: item.picto.label(language),
                excludeSemantics: true,
                child: Container(
                  width: pictoSize,
                  padding: const EdgeInsets.all(10),
                  // Fond blanc même en thème sombre : les pictogrammes ont
                  // des contours noirs.
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFDDD5C6)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: pictoSize - 34,
                        child: item.image.isEmpty
                            ? const Icon(
                                Icons.image_outlined,
                                color: Color(0xFF5B6875),
                              )
                            : PictogramImage(item.image),
                      ),
                      PictoLabel(
                        item.picto.label(language),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2F3A45),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        if (text.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text(
            text,
            textAlign: TextAlign.center,
            style:
                textStyle ??
                Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ],
    );
  }
}

/// Le mot d'une réponse : « Oui », « Non », « D'accord », « Aide-moi ».
String replyLabel(MessageReply reply) => 'messages.replies.${reply.id}'.tr();
