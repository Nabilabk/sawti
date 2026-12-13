import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/child_avatar.dart';
import '../../data/child_profile.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/models/child.dart';
import '../../data/models/emergency_card.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/emergency_repository.dart';
import 'emergency_labels.dart';

/// « Ma carte », côté enfant : la fiche d'urgence en grand, pour un adulte
/// (enseignant, secouriste). Chaque titre est écrit en français ET en
/// arabe, avec un bouton pour appeler chaque contact.
class MyCardScreen extends ConsumerWidget {
  const MyCardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    final labels = ref.watch(bilingualLabelsProvider).value;
    if (child == null || labels == null) {
      return const Scaffold(body: LoadingView());
    }
    final card =
        ref.watch(emergencyCardProvider(child.id)).value ??
        const EmergencyCard();
    return Scaffold(
      appBar: AppBar(
        title: Text(labels.both('my_card')),
        backgroundColor: const Color(0xFFC62828),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: EmergencyCardView(child: child, card: card, labels: labels),
          ),
        ),
      ),
    );
  }
}

/// Une icône pour chaque phrase cochée par le parent.
IconData emergencyIcon(String key) => switch (key) {
  'help_calm_voice' => Icons.volume_down_rounded,
  'help_wait' => Icons.hourglass_bottom_rounded,
  'help_pictures' => Icons.image_outlined,
  'help_no_touch' => Icons.do_not_touch_outlined,
  'help_no_name' => Icons.hearing_disabled_outlined,
  'help_runs_away' => Icons.directions_run_rounded,
  'help_pain' => Icons.healing_outlined,
  'help_no_danger' => Icons.warning_amber_rounded,
  'sense_noise' => Icons.volume_up_rounded,
  'sense_light' => Icons.wb_sunny_outlined,
  'sense_crowd' => Icons.groups_outlined,
  'sense_touch' => Icons.pan_tool_outlined,
  'sense_smells' => Icons.air_rounded,
  'sense_change' => Icons.swap_horiz_rounded,
  'speech_speaks' => Icons.record_voice_over_outlined,
  'speech_few_words' => Icons.chat_bubble_outline_rounded,
  'speech_no_speech' => Icons.voice_over_off_outlined,
  'tool_pictograms' => Icons.grid_view_rounded,
  'tool_tablet' => Icons.tablet_android_rounded,
  'tool_signs' => Icons.sign_language_outlined,
  'tool_gestures' => Icons.back_hand_outlined,
  'tool_writing' => Icons.edit_note_rounded,
  _ => Icons.check_circle_outline_rounded,
};

/// La fiche en grand (aussi utilisée pour l'aperçu côté parent).
///
/// Dans l'ordre où un adulte en a besoin : qui est l'enfant, comment
/// l'aider, qui appeler, sa santé, comment il communique, ce qui le gêne
/// et ce qui le calme. Les sections vides ne s'affichent pas. Les phrases
/// cochées par le parent sont écrites en français ET en arabe.
///
/// Personnalisée : l'en-tête prend la couleur préférée de l'enfant, avec
/// sa photo ou son avatar.
class EmergencyCardView extends StatelessWidget {
  const EmergencyCardView({
    super.key,
    required this.child,
    required this.card,
    required this.labels,
  });

  final Child child;
  final EmergencyCard card;
  final BilingualLabels labels;

  static const Color red = Color(0xFFC62828);
  static const Color green = Color(0xFF1B7F4C);
  static const Color blue = Color(0xFF2F6690);
  static const Color amber = Color(0xFFB26A00);
  static const Color purple = Color(0xFF6A4C9C);

  Future<void> _call(BuildContext context, EmergencyContact contact) async {
    final uri = Uri(scheme: 'tel', path: contact.dialable);
    var ok = false;
    try {
      ok = await launchUrl(uri);
    } catch (_) {
      ok = false;
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text('emergency.call_error'.tr())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final dark = theme.brightness == Brightness.dark;
    final accent =
        colorFromProfile(child.favoriteColor) ?? favoriteColors['bleu']!;
    final surface = theme.colorScheme.surfaceContainerLow;

    final scale = MediaQuery.textScalerOf(context).scale(1);

    /// Un texte en français à gauche et en arabe à droite. S'il n'y a pas
    /// la place (petit téléphone, gros texte), le français au-dessus et
    /// l'arabe en dessous, aligné à droite : aucun mot coupé en deux.
    Widget bilingual(
      String fr,
      String ar, {
      TextStyle? style,
      CrossAxisAlignment align = CrossAxisAlignment.start,
    }) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final frText = Text(
            fr,
            textDirection: ui.TextDirection.ltr,
            style: style,
          );
          final arText = Text(
            ar,
            textDirection: ui.TextDirection.rtl,
            style: style,
          );
          if (constraints.maxWidth / scale < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                frText,
                Align(alignment: Alignment.centerRight, child: arText),
              ],
            );
          }
          return Row(
            crossAxisAlignment: align,
            children: [
              Expanded(child: frText),
              const SizedBox(width: 12),
              Expanded(child: arText),
            ],
          );
        },
      );
    }

    /// Une section : un cadre arrondi avec une pastille d'icône colorée et
    /// un titre bilingue.
    Widget section({
      required String key,
      required IconData icon,
      required Color color,
      required List<Widget> children,
    }) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Container(
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              color.withValues(alpha: dark ? 0.16 : 0.07),
              surface,
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: bilingual(
                      labels.fr(key),
                      labels.ar(key),
                      align: CrossAxisAlignment.center,
                      style: textTheme.titleMedium?.copyWith(
                        color: dark ? Colors.white : color,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...children,
            ],
          ),
        ),
      );
    }

    /// Une phrase cochée : son icône, le français et l'arabe.
    Widget item(String key, Color color) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: color.withValues(alpha: dark ? 0.3 : 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                emergencyIcon(key),
                size: 20,
                color: dark ? Colors.white : color,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: bilingual(
                labels.fr(key),
                labels.ar(key),
                style: textTheme.titleMedium,
              ),
            ),
          ],
        ),
      );
    }

    /// Un texte libre écrit par le parent, avec son titre bilingue.
    Widget free(String key, String value, Color color) {
      if (value.trim().isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bilingual(
              labels.fr(key),
              labels.ar(key),
              style: textTheme.labelLarge?.copyWith(
                color: dark ? Colors.white70 : color,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(value.trim(), style: textTheme.titleLarge),
          ],
        ),
      );
    }

    final contacts = card.filledContacts;
    final age = child.age;
    // Les couleurs préférées sont douces : texte foncé dessus. Texte
    // blanc seulement sur une couleur libre foncée.
    final onAccent = accent.computeLuminance() > 0.2
        ? const Color(0xFF1F2933)
        : Colors.white;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        // Qui je suis : en-tête à la couleur préférée de l'enfant.
        ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: red,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.emergency_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: bilingual(
                        labels.fr('heading'),
                        labels.ar('heading'),
                        align: CrossAxisAlignment.center,
                        style: textTheme.titleSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [
                      accent,
                      Color.lerp(accent, Colors.white, dark ? 0.1 : 0.45)!,
                    ],
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Petit écran ou gros texte : l'avatar au-dessus.
                    final narrow = constraints.maxWidth / scale < 360;
                    final avatar = Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: ChildAvatar(
                        firstName: child.firstName,
                        photo: child.photo,
                        avatar: child.avatar,
                        radius: 44,
                      ),
                    );
                    final identity = Column(
                      crossAxisAlignment: narrow
                          ? CrossAxisAlignment.center
                          : CrossAxisAlignment.start,
                      children: [
                        Text(
                          child.firstName,
                          textAlign: TextAlign.center,
                          style: textTheme.headlineMedium?.copyWith(
                            color: onAccent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (age > 0)
                          Text(
                            '${labels.fr('age').replaceAll('{}', '$age')} · '
                            '${labels.ar('age').replaceAll('{}', '$age')}',
                            textAlign: TextAlign.center,
                            style: textTheme.titleMedium?.copyWith(
                              color: onAccent,
                            ),
                          ),
                      ],
                    );
                    // Le badge « Je suis autiste » (symbole de l'infini,
                    // utilisé par les personnes autistes), sur toute la
                    // largeur : le français, puis l'arabe.
                    final badge = Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.all_inclusive_rounded,
                            size: 24,
                            color: Color(0xFF1F2933),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: bilingual(
                              labels.fr('autism_note'),
                              labels.ar('autism_note'),
                              align: CrossAxisAlignment.center,
                              style: textTheme.titleMedium?.copyWith(
                                color: const Color(0xFF1F2933),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (narrow) ...[
                          Center(child: avatar),
                          const SizedBox(height: 10),
                          identity,
                        ] else
                          Row(
                            children: [
                              avatar,
                              const SizedBox(width: 16),
                              Expanded(child: identity),
                            ],
                          ),
                        const SizedBox(height: 12),
                        badge,
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        // Comment m'aider.
        if (card.help.isNotEmpty)
          section(
            key: 'how_to_help',
            icon: Icons.volunteer_activism_rounded,
            color: blue,
            children: [for (final key in card.help) item('help_$key', blue)],
          ),

        // Appelez.
        if (contacts.isNotEmpty)
          section(
            key: 'contacts',
            icon: Icons.call_rounded,
            color: green,
            children: [
              for (final contact in contacts)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: green.withValues(alpha: 0.15),
                            foregroundColor: dark ? Colors.white : green,
                            child: Text(
                              contact.name.trim().isEmpty
                                  ? '?'
                                  : contact.name.trim()[0].toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  [
                                    contact.name,
                                    if (contact.relation.trim().isNotEmpty)
                                      '(${contact.relation})',
                                  ].join(' '),
                                  style: textTheme.titleLarge,
                                ),
                                Text(
                                  contact.phone,
                                  textDirection: ui.TextDirection.ltr,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (contact.dialable.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        // Grand bouton, toute la largeur : facile à toucher.
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: green,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(56),
                          ),
                          onPressed: () => _call(context, contact),
                          icon: const Icon(Icons.call_rounded),
                          label: Text(
                            '${contact.name} · ${labels.both('call')}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),

        // Santé : en rouge.
        if (card.hasHealth)
          section(
            key: 'health',
            icon: Icons.medical_services_rounded,
            color: red,
            children: [
              free('allergies', card.allergies, red),
              free('medications', card.medications, red),
              free('medical', card.medical, red),
            ],
          ),

        // Comment je communique.
        if (card.hasCommunication)
          section(
            key: 'communication',
            icon: Icons.forum_rounded,
            color: purple,
            children: [
              if (card.speech.isNotEmpty) item('speech_${card.speech}', purple),
              for (final key in card.tools) item('tool_$key', purple),
              if (card.languages.isNotEmpty || card.otherLanguage.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: bilingual(
                    '${labels.fr('understand')} : ${[for (final key in card.languages) labels.fr('lang_$key'), if (card.otherLanguage.isNotEmpty) card.otherLanguage].join(', ')}',
                    '${labels.ar('understand')}: ${[for (final key in card.languages) labels.ar('lang_$key'), if (card.otherLanguage.isNotEmpty) card.otherLanguage].join('، ')}',
                    style: textTheme.titleMedium,
                  ),
                ),
              if (card.communication.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(card.communication, style: textTheme.titleMedium),
                ),
            ],
          ),

        // Ce qui me gêne.
        if (card.sensitive.isNotEmpty || card.triggers.isNotEmpty)
          section(
            key: 'sensitive',
            icon: Icons.do_not_disturb_on_rounded,
            color: amber,
            children: [
              for (final key in card.sensitive) item('sense_$key', amber),
              free('triggers', card.triggers, amber),
            ],
          ),

        // Ce qui me calme.
        if (card.calms.isNotEmpty)
          section(
            key: 'calms',
            icon: Icons.spa_rounded,
            color: green,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(card.calms, style: textTheme.titleLarge),
              ),
            ],
          ),
      ],
    );
  }
}
