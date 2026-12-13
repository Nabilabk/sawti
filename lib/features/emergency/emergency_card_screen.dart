import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/parent_theme.dart';
import '../../core/monitoring.dart';
import '../../core/widgets/child_avatar.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/loading_view.dart';
import '../../data/child_profile.dart';
import '../../data/models/child.dart';
import '../../data/models/emergency_card.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/emergency_repository.dart';
import 'emergency_labels.dart';
import 'emergency_pdf.dart';
import 'my_card_screen.dart';

/// Écran parent « Fiche d'urgence » de l'enfant actif.
///
/// Dans l'ordre où un adulte en a besoin : comment l'aider, qui appeler,
/// sa santé, sa communication, ce qui le gêne et ce qui le calme. La
/// plupart des réponses se cochent ; elles s'affichent sur la carte en
/// français et en arabe. Aperçu « Ma carte » et PDF format carte.
class EmergencyCardScreen extends ConsumerWidget {
  const EmergencyCardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(selectedChildProvider);
    if (child == null) {
      return Scaffold(
        appBar: AppBar(title: Text('emergency.title'.tr())),
        body: EmptyState(
          message: 'emergency.no_child'.tr(),
          icon: Icons.child_care_rounded,
        ),
      );
    }
    final card = ref.watch(emergencyCardProvider(child.id));
    final initial = card.value;
    if (initial == null) {
      return Scaffold(
        appBar: AppBar(title: Text('emergency.title'.tr())),
        body: const LoadingView(),
      );
    }
    // Le formulaire garde ce qui est en train d'être écrit, même si une
    // copie plus récente arrive du serveur.
    return _EmergencyForm(
      key: ValueKey(child.id),
      child: child,
      initial: initial,
    );
  }
}

class _ContactFields {
  _ContactFields(EmergencyContact contact)
    : name = TextEditingController(text: contact.name),
      relation = TextEditingController(text: contact.relation),
      phone = TextEditingController(text: contact.phone);

  final TextEditingController name;
  final TextEditingController relation;
  final TextEditingController phone;

  List<TextEditingController> get all => [name, relation, phone];

  EmergencyContact get value => EmergencyContact(
    name: name.text.trim(),
    relation: relation.text.trim(),
    phone: phone.text.trim(),
  );

  void dispose() {
    for (final controller in all) {
      controller.dispose();
    }
  }
}

class _EmergencyForm extends ConsumerStatefulWidget {
  const _EmergencyForm({super.key, required this.child, required this.initial});

  final Child child;
  final EmergencyCard initial;

  @override
  ConsumerState<_EmergencyForm> createState() => _EmergencyFormState();
}

class _EmergencyFormState extends ConsumerState<_EmergencyForm> {
  late String _speech = widget.initial.speech;
  late final Set<String> _languages = {...widget.initial.languages};
  late final Set<String> _tools = {...widget.initial.tools};
  late final Set<String> _help = {...widget.initial.help};
  late final Set<String> _sensitive = {...widget.initial.sensitive};

  late final _otherLanguage = TextEditingController(
    text: widget.initial.otherLanguage,
  );
  late final _communication = TextEditingController(
    text: widget.initial.communication,
  );
  late final _triggers = TextEditingController(text: widget.initial.triggers);
  late final _calms = TextEditingController(text: widget.initial.calms);
  late final _allergies = TextEditingController(text: widget.initial.allergies);
  late final _medications = TextEditingController(
    text: widget.initial.medications,
  );
  late final _medical = TextEditingController(text: widget.initial.medical);
  late final List<_ContactFields> _contacts = [
    for (final contact in widget.initial.filledContacts)
      _ContactFields(contact),
    if (widget.initial.filledContacts.isEmpty)
      _ContactFields(const EmergencyContact()),
  ];

  bool _saving = false;
  bool _dirty = false;

  List<TextEditingController> get _texts => [
    _otherLanguage,
    _communication,
    _triggers,
    _calms,
    _allergies,
    _medications,
    _medical,
  ];

  @override
  void initState() {
    super.initState();
    for (final controller in _texts) {
      controller.addListener(_changed);
    }
    for (final contact in _contacts) {
      for (final controller in contact.all) {
        controller.addListener(_changed);
      }
    }
  }

  /// Un champ a changé : « pas encore enregistré », et la barre des
  /// parties remplies se met à jour (sans tout redessiner à chaque lettre).
  int? _lastFilled;

  void _changed() {
    if (!mounted) return;
    final filled = _filledSections;
    if (_dirty && filled == _lastFilled) return;
    setState(() {
      _dirty = true;
      _lastFilled = filled;
    });
  }

  @override
  void dispose() {
    for (final controller in _texts) {
      controller.dispose();
    }
    for (final contact in _contacts) {
      contact.dispose();
    }
    super.dispose();
  }

  EmergencyCard get _card => EmergencyCard(
    speech: _speech,
    languages: [
      for (final key in EmergencyCard.languageOptions)
        if (_languages.contains(key)) key,
    ],
    otherLanguage: _otherLanguage.text.trim(),
    tools: [
      for (final key in EmergencyCard.toolOptions)
        if (_tools.contains(key)) key,
    ],
    communication: _communication.text.trim(),
    help: [
      for (final key in EmergencyCard.helpOptions)
        if (_help.contains(key)) key,
    ],
    sensitive: [
      for (final key in EmergencyCard.sensitiveOptions)
        if (_sensitive.contains(key)) key,
    ],
    triggers: _triggers.text.trim(),
    calms: _calms.text.trim(),
    allergies: _allergies.text.trim(),
    medications: _medications.text.trim(),
    medical: _medical.text.trim(),
    contacts: [for (final c in _contacts) c.value],
  );

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final result = await saveEmergencyCard(ref, widget.child.id, _card);
      if (!mounted) return;
      setState(() => _dirty = false);
      _message(
        result == EmergencySaveResult.sent
            ? 'emergency.saved'.tr(args: [widget.child.firstName])
            : 'emergency.saved_pending'.tr(),
      );
    } on FirebaseException catch (error, stack) {
      Monitoring.reportError(error, stack, reason: "Fiche d'urgence");
      if (mounted) {
        setState(() => _dirty = false);
        _message('emergency.save_error'.tr(args: [error.code]));
      }
    } catch (error, stack) {
      Monitoring.reportError(error, stack, reason: "Fiche d'urgence");
      if (mounted) {
        _message('emergency.save_error'.tr(args: ['$error']));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _preview() async {
    final labels = await ref.read(bilingualLabelsProvider.future);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text(labels.both('my_card')),
            backgroundColor: const Color(0xFFC62828),
            foregroundColor: Colors.white,
          ),
          body: EmergencyCardView(
            child: widget.child,
            card: _card,
            labels: labels,
          ),
        ),
      ),
    );
  }

  Future<void> _print() async {
    try {
      final labels = await ref.read(bilingualLabelsProvider.future);
      await printEmergencyCard(
        child: widget.child,
        card: _card,
        labels: labels,
      );
    } catch (error, stack) {
      Monitoring.reportError(error, stack, reason: "PDF fiche d'urgence");
      if (mounted) _message('emergency.pdf_error'.tr());
    }
  }

  void _toggle(Set<String> set, String key, bool on) {
    setState(() {
      on ? set.add(key) : set.remove(key);
      _dirty = true;
    });
  }

  // ------------------------------------------------------------ Morceaux

  /// Une section : titre, aide éventuelle, puis le contenu dans une carte.
  Widget _section(
    String title,
    IconData icon,
    List<Widget> children, {
    String? hint,
    Color? accent,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Pastille de la même couleur que la section de la carte.
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent ?? ParentColors.ink,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: ParentTheme.body(
                    16,
                    weight: FontWeight.w700,
                    color: accent ?? ParentColors.text,
                  ),
                ),
              ),
            ],
          ),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(
              hint,
              style: ParentTheme.body(13, color: ParentColors.textMuted),
            ),
          ],
          const SizedBox(height: 10),
          ParentCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  /// Des cases à cocher en pastilles, avec le texte de la carte.
  Widget _chips(Set<String> selected, List<String> options, String prefix) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final key in options)
          FilterChip(
            avatar: selected.contains(key)
                ? null
                : Icon(emergencyIcon('$prefix$key'), size: 18),
            label: Text('emergency.card.$prefix$key'.tr()),
            selected: selected.contains(key),
            onSelected: (on) => _toggle(selected, key, on),
          ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8, top: 4),
    child: Text(text, style: ParentTheme.body(14, weight: FontWeight.w600)),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    String? hint,
    IconData? icon,
    int maxLines = 2,
    TextInputType? keyboard,
    ui.TextDirection? direction,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        minLines: 1,
        maxLines: maxLines,
        maxLength: 160,
        keyboardType: keyboard,
        textDirection: direction,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
          counterText: '',
        ),
      ),
    );
  }

  Widget _contact(int index, _ContactFields contact) {
    return Padding(
      padding: EdgeInsets.only(top: index == 0 ? 0 : 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: CircleAvatar(
              radius: 14,
              backgroundColor: ParentColors.accentSoft,
              child: Text(
                '${index + 1}',
                style: ParentTheme.body(13, weight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              children: [
                _field(
                  contact.name,
                  'emergency.contact_name'.tr(),
                  icon: Icons.person_outline,
                  maxLines: 1,
                ),
                _field(
                  contact.relation,
                  'emergency.contact_relation'.tr(),
                  hint: 'emergency.contact_relation_hint'.tr(),
                  icon: Icons.family_restroom_outlined,
                  maxLines: 1,
                ),
                _field(
                  contact.phone,
                  'emergency.contact_phone'.tr(),
                  icon: Icons.call_outlined,
                  maxLines: 1,
                  keyboard: TextInputType.phone,
                  direction: ui.TextDirection.ltr,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'emergency.remove_contact'.tr(),
            onPressed: _contacts.length <= 1
                ? null
                : () => setState(() {
                    _contacts.removeAt(index).dispose();
                    _dirty = true;
                  }),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }

  /// Les 5 parties de la fiche déjà remplies.
  int get _filledSections {
    bool any(List<TextEditingController> fields) =>
        fields.any((c) => c.text.trim().isNotEmpty);
    return [
      _help.isNotEmpty,
      _contacts.any((c) => c.phone.text.trim().isNotEmpty),
      any([_allergies, _medications, _medical]),
      _speech.isNotEmpty ||
          _languages.isNotEmpty ||
          _tools.isNotEmpty ||
          any([_otherLanguage, _communication]),
      _sensitive.isNotEmpty || any([_triggers, _calms]),
    ].where((filled) => filled).length;
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final name = child.firstName;
    return Scaffold(
      appBar: AppBar(
        title: Text('emergency.title'.tr()),
        actions: [
          IconButton(
            tooltip: 'emergency.preview'.tr(),
            icon: const Icon(Icons.visibility_outlined),
            onPressed: _preview,
          ),
          IconButton(
            tooltip: 'emergency.print'.tr(),
            icon: const Icon(Icons.print_outlined),
            onPressed: _print,
          ),
        ],
      ),
      // Le bouton « Enregistrer » reste toujours visible en bas.
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          decoration: const BoxDecoration(
            color: ParentColors.surface,
            border: Border(top: BorderSide(color: ParentColors.border)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_dirty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'emergency.unsaved'.tr(),
                    style: ParentTheme.body(12.5, color: ParentColors.amber),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text('emergency.save'.tr()),
                ),
              ),
            ],
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _Header(
                child: child,
                filled: _filledSections,
                onPreview: _preview,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: ParentColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'emergency.private_note'.tr(),
                      style: ParentTheme.body(
                        12.5,
                        color: ParentColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),

              // 1. Comment l'aider.
              _section(
                'emergency.section_help'.tr(),
                Icons.volunteer_activism_outlined,
                hint: 'emergency.check_hint'.tr(),
                accent: EmergencyCardView.blue,
                [_chips(_help, EmergencyCard.helpOptions, 'help_')],
              ),

              // 2. Qui appeler.
              _section(
                'emergency.section_contacts'.tr(),
                Icons.call_outlined,
                accent: EmergencyCardView.green,
                [
                  for (final (i, contact) in _contacts.indexed)
                    _contact(i, contact),
                  if (_contacts.length < EmergencyCard.maxContacts)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextButton.icon(
                          onPressed: () => setState(() {
                            final fields = _ContactFields(
                              const EmergencyContact(),
                            );
                            for (final controller in fields.all) {
                              controller.addListener(_changed);
                            }
                            _contacts.add(fields);
                          }),
                          icon: const Icon(Icons.add),
                          label: Text('emergency.add_contact'.tr()),
                        ),
                      ),
                    ),
                ],
              ),

              // 3. Santé.
              _section(
                'emergency.section_health'.tr(),
                Icons.medical_services_outlined,
                hint: 'emergency.health_hint'.tr(),
                accent: EmergencyCardView.red,
                [
                  _field(
                    _allergies,
                    'emergency.allergies'.tr(),
                    hint: 'emergency.allergies_hint'.tr(),
                    icon: Icons.no_food_outlined,
                  ),
                  _field(
                    _medications,
                    'emergency.medications'.tr(),
                    hint: 'emergency.medications_hint'.tr(),
                    icon: Icons.medication_outlined,
                  ),
                  _field(
                    _medical,
                    'emergency.medical'.tr(),
                    hint: 'emergency.medical_hint'.tr(),
                    icon: Icons.healing_outlined,
                  ),
                ],
              ),

              // 4. Communication.
              _section(
                'emergency.section_communication'.tr(),
                Icons.forum_outlined,
                accent: EmergencyCardView.purple,
                [
                  _label('emergency.speech_question'.tr(args: [name])),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final key in EmergencyCard.speechOptions)
                        ChoiceChip(
                          label: Text('emergency.card.speech_$key'.tr()),
                          selected: _speech == key,
                          onSelected: (on) => setState(() {
                            _speech = on ? key : '';
                            _dirty = true;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _label('emergency.languages_question'.tr()),
                  _chips(_languages, EmergencyCard.languageOptions, 'lang_'),
                  _field(
                    _otherLanguage,
                    'emergency.other_language'.tr(),
                    icon: Icons.translate,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 16),
                  _label('emergency.tools_question'.tr()),
                  _chips(_tools, EmergencyCard.toolOptions, 'tool_'),
                  _field(
                    _communication,
                    'emergency.communication_more'.tr(),
                    hint: 'emergency.communication_hint'.tr(),
                    icon: Icons.notes_outlined,
                  ),
                ],
              ),

              // 5. Ce qui le gêne, ce qui le calme.
              _section(
                'emergency.section_sensitive'.tr(),
                Icons.spa_outlined,
                accent: EmergencyCardView.amber,
                [
                  _label('emergency.sensitive_question'.tr()),
                  _chips(_sensitive, EmergencyCard.sensitiveOptions, 'sense_'),
                  _field(
                    _triggers,
                    'emergency.triggers'.tr(),
                    hint: 'emergency.triggers_hint'.tr(),
                    icon: Icons.warning_amber_rounded,
                  ),
                  _field(
                    _calms,
                    'emergency.calms'.tr(),
                    hint: 'emergency.calms_hint'.tr(),
                    icon: Icons.favorite_border,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: _preview,
                icon: const Icon(Icons.visibility_outlined),
                label: Text('emergency.preview'.tr()),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _print,
                icon: const Icon(Icons.credit_card_rounded),
                label: Text('emergency.print'.tr()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// En haut du formulaire : l'enfant, dans sa couleur préférée, et ce qui
/// est déjà rempli (« 3 parties sur 5 »).
class _Header extends StatelessWidget {
  const _Header({
    required this.child,
    required this.filled,
    required this.onPreview,
  });

  final Child child;
  final int filled;
  final VoidCallback onPreview;

  static const int total = 5;

  @override
  Widget build(BuildContext context) {
    final accent =
        colorFromProfile(child.favoriteColor) ?? favoriteColors['bleu']!;
    const ink = Color(0xFF1F2933);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ParentTheme.radius),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [accent, Color.lerp(accent, Colors.white, 0.55)!],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: ChildAvatar(
                  firstName: child.firstName,
                  photo: child.photo,
                  avatar: child.avatar,
                  radius: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'emergency.header_title'.tr(args: [child.firstName]),
                      style: ParentTheme.body(
                        18,
                        weight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'emergency.intro'.tr(args: [child.firstName]),
                      style: ParentTheme.body(13, color: ink),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'emergency.progress'.tr(args: ['$filled', '$total']),
                      style: ParentTheme.body(
                        13,
                        weight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: filled / total,
                        minHeight: 8,
                        color: ink,
                        backgroundColor: Colors.white.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: ink,
                ),
                onPressed: onPreview,
                icon: const Icon(Icons.badge_outlined),
                label: Text('emergency.see_card'.tr()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
