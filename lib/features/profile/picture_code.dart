import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/pictogram_image.dart';
import '../../data/models/child.dart';
import '../../data/models/sticker.dart';
import '../../data/seed/stickers.dart';
import '../settings/settings_provider.dart';

/// Les 9 images du code image : des autocollants connus des enfants
/// (arc-en-ciel, ballon, cœur…).
final List<Sticker> pictureCodeImages = [
  for (final s in stickers)
    if (s.id != 'poisson') s,
].take(9).toList();

/// Nombre d'images d'un code.
const int pictureCodeLength = 3;

/// Les codes image des enfants, sur cet appareil (réglage « Appareil
/// partagé »). L'état : les ids des enfants qui ont un code.
///
/// Le code n'est jamais gardé en clair : seulement son empreinte SHA-256
/// (avec l'id de l'enfant). Après 3 erreurs, il faut attendre 30 s (ou
/// qu'un adulte tape le code parent).
class PictureCodes extends Notifier<Set<String>> {
  static const String _prefix = 'code_image_';
  static const int triesBeforeWait = 3;
  static const Duration wait = Duration(seconds: 30);

  /// Erreurs et fin d'attente par enfant (le temps de la session).
  final Map<String, int> _fails = {};
  final Map<String, DateTime> _waitUntil = {};

  @override
  Set<String> build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return {
      for (final key in prefs.getKeys())
        if (key.startsWith(_prefix)) key.substring(_prefix.length),
    };
  }

  static String _hash(String childId, List<String> code) =>
      sha256.convert(utf8.encode('$childId:${code.join(',')}')).toString();

  bool has(String childId) => state.contains(childId);

  Future<void> save(String childId, List<String> code) async {
    await ref
        .read(sharedPreferencesProvider)
        .setString('$_prefix$childId', _hash(childId, code));
    _fails.remove(childId);
    _waitUntil.remove(childId);
    state = {...state, childId};
  }

  Future<void> remove(String childId) async {
    await ref.read(sharedPreferencesProvider).remove('$_prefix$childId');
    state = {...state}..remove(childId);
  }

  /// Fin de l'attente en cours, ou `null` si l'enfant peut essayer.
  DateTime? waitingUntil(String childId) {
    final until = _waitUntil[childId];
    return until != null && until.isAfter(DateTime.now()) ? until : null;
  }

  /// Vrai si [code] est le bon. Compte les erreurs.
  bool check(String childId, List<String> code) {
    if (waitingUntil(childId) != null) return false;
    final saved = ref
        .read(sharedPreferencesProvider)
        .getString('$_prefix$childId');
    if (saved != null && saved == _hash(childId, code)) {
      _fails.remove(childId);
      return true;
    }
    final fails = (_fails[childId] ?? 0) + 1;
    if (fails >= triesBeforeWait) {
      _fails.remove(childId);
      _waitUntil[childId] = DateTime.now().add(wait);
    } else {
      _fails[childId] = fails;
    }
    return false;
  }
}

final pictureCodesProvider = NotifierProvider<PictureCodes, Set<String>>(
  PictureCodes.new,
);

/// Le clavier en images : les 3 cases du code en haut, les 9 images en
/// dessous. Tout se fait en silence : un code secret ne se dit pas à voix
/// haute. Quand les 3 cases sont remplies, [onComplete] reçoit le code.
class PictureCodePad extends ConsumerStatefulWidget {
  const PictureCodePad({
    super.key,
    required this.onComplete,
    this.enabled = true,
  });

  final ValueChanged<List<String>> onComplete;
  final bool enabled;

  @override
  ConsumerState<PictureCodePad> createState() => PictureCodePadState();
}

class PictureCodePadState extends ConsumerState<PictureCodePad> {
  final List<Sticker> _picked = [];

  /// Vide les cases (code faux, ou nouvelle saisie).
  void clear() => setState(_picked.clear);

  void _tap(Sticker sticker) {
    // En silence : un code secret ne se dit pas à voix haute.
    if (!widget.enabled || _picked.length >= pictureCodeLength) return;
    setState(() => _picked.add(sticker));
    if (_picked.length == pictureCodeLength) {
      final code = [for (final s in _picked) s.id];
      // Laisse voir la 3e image une seconde avant de vérifier.
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        if (mounted) widget.onComplete(code);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final language = context.locale.languageCode;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Les 3 cases du code.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < pictureCodeLength; i++)
              Semantics(
                label: 'profile.code_slot'.tr(args: ['${i + 1}']),
                value: i < _picked.length ? _picked[i].name(language) : null,
                child: Container(
                  width: 56,
                  height: 56,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: i < _picked.length
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: 3,
                    ),
                  ),
                  child: i < _picked.length
                      ? ExcludeSemantics(
                          child: PictogramImage(_picked[i].image),
                        )
                      : null,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        // Les 9 images, 3 par ligne. Des lignes à taille fixe (et non une
        // grille) : une boîte de dialogue mesure son contenu, ce qu'une
        // grille ne sait pas faire.
        for (var row = 0; row < pictureCodeImages.length; row += 3)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final sticker in pictureCodeImages.skip(row).take(3))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Semantics(
                      button: true,
                      label: sticker.name(language),
                      excludeSemantics: true,
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: widget.enabled ? () => _tap(sticker) : null,
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: SizedBox.square(
                              dimension: 64,
                              child: Opacity(
                                opacity: widget.enabled ? 1 : 0.4,
                                child: PictogramImage(sticker.image),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _picked.isEmpty || !widget.enabled ? null : clear,
          icon: const Icon(Icons.backspace_outlined),
          label: Text('profile.code_erase'.tr()),
        ),
      ],
    );
  }
}

/// L'enfant tape son code image pour ouvrir son espace. Renvoie `true`
/// si le code est bon, ou si un adulte a tapé le code parent
/// ([adultUnlock]).
Future<bool> showChildPictureCode(
  BuildContext context, {
  required Child child,
  required Future<bool> Function() adultUnlock,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) =>
        _ChildCodeDialog(child: child, adultUnlock: adultUnlock),
  );
  return result ?? false;
}

class _ChildCodeDialog extends ConsumerStatefulWidget {
  const _ChildCodeDialog({required this.child, required this.adultUnlock});

  final Child child;
  final Future<bool> Function() adultUnlock;

  @override
  ConsumerState<_ChildCodeDialog> createState() => _ChildCodeDialogState();
}

class _ChildCodeDialogState extends ConsumerState<_ChildCodeDialog> {
  final _pad = GlobalKey<PictureCodePadState>();
  String? _message;
  Timer? _waitTimer;

  @override
  void initState() {
    super.initState();
    _updateWait();
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    super.dispose();
  }

  bool get _waiting =>
      ref.read(pictureCodesProvider.notifier).waitingUntil(widget.child.id) !=
      null;

  /// Pendant l'attente : message doux, puis le clavier revient tout seul.
  void _updateWait() {
    final until = ref
        .read(pictureCodesProvider.notifier)
        .waitingUntil(widget.child.id);
    _waitTimer?.cancel();
    if (until == null) return;
    _message = 'profile.code_wait'.tr();
    _waitTimer = Timer(until.difference(DateTime.now()), () {
      if (mounted) setState(() => _message = null);
    });
  }

  void _onComplete(List<String> code) {
    final ok = ref
        .read(pictureCodesProvider.notifier)
        .check(widget.child.id, code);
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    _pad.currentState?.clear();
    setState(() {
      _message = 'profile.code_wrong'.tr();
      _updateWait();
    });
  }

  Future<void> _adult() async {
    final navigator = Navigator.of(context);
    if (await widget.adultUnlock()) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(
        'profile.code_title'.tr(args: [widget.child.firstName]),
        textAlign: TextAlign.center,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _message ?? 'profile.code_hint'.tr(),
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            PictureCodePad(
              key: _pad,
              enabled: !_waiting,
              onComplete: _onComplete,
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _adult,
          icon: const Icon(Icons.lock_outline_rounded),
          label: Text('profile.code_adult'.tr()),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('common.cancel'.tr()),
        ),
      ],
    );
  }
}

/// Le parent choisit le code image d'un enfant : 3 images, puis les
/// mêmes pour confirmer. Renvoie `true` si le code est enregistré.
Future<bool> showCreatePictureCode(BuildContext context, Child child) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => _CreateCodeDialog(child: child),
  );
  return result ?? false;
}

class _CreateCodeDialog extends ConsumerStatefulWidget {
  const _CreateCodeDialog({required this.child});

  final Child child;

  @override
  ConsumerState<_CreateCodeDialog> createState() => _CreateCodeDialogState();
}

class _CreateCodeDialogState extends ConsumerState<_CreateCodeDialog> {
  final _pad = GlobalKey<PictureCodePadState>();
  List<String>? _first;
  bool _mismatch = false;

  Future<void> _onComplete(List<String> code) async {
    final first = _first;
    if (first == null) {
      _pad.currentState?.clear();
      setState(() {
        _first = code;
        _mismatch = false;
      });
      return;
    }
    if (first.join(',') != code.join(',')) {
      _pad.currentState?.clear();
      setState(() {
        _first = null;
        _mismatch = true;
      });
      return;
    }
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    await ref.read(pictureCodesProvider.notifier).save(widget.child.id, code);
    messenger?.showSnackBar(SnackBar(content: Text('profile.code_saved'.tr())));
    navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final hint = _mismatch
        ? 'profile.code_mismatch'.tr()
        : _first == null
        ? 'profile.code_create_hint'.tr()
        : 'profile.code_confirm_hint'.tr();
    return AlertDialog(
      title: Text(
        'profile.code_create_title'.tr(args: [widget.child.firstName]),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hint, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            PictureCodePad(key: _pad, onComplete: _onComplete),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('common.cancel'.tr()),
        ),
      ],
    );
  }
}
