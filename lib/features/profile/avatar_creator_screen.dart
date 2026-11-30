import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/widgets/big_button.dart';
import 'photo_crop_dialog.dart' show avatarPhotoSize;

/// Ouvre le créateur d'avatar en plein écran. Renvoie l'avatar composé en
/// `data:image/png;base64,...` (400 × 400 px), ou `null` si annulé.
Future<String?> showAvatarCreator(BuildContext context) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => const AvatarCreatorScreen(),
    ),
  );
}

const _dir = 'assets/avatar_parts';
const _faces = ['rond', 'ovale', 'carre'];
const _eyes = ['rond', 'amande', 'rieurs', 'grands'];
const _mouths = ['sourire', 'grand', 'petit', 'ouvert'];
const _hairs = [
  '',
  'court',
  'long',
  'boucle',
  'couettes',
  'chignon',
  'queue',
  'rase',
  'tresses',
  'foulard',
];
const _clothes = [
  'tshirt',
  'pull',
  'robe',
  'salopette',
  'capuche',
  'chemise',
  'djellaba',
];
const _accessories = [
  '',
  'lunettes',
  'casquette',
  'noeud',
  'bandeau',
  'couronne',
  'casque',
  'etoile',
];

/// Coiffures qui ont aussi une partie derrière la tête.
const _hairsWithBack = {'long', 'queue', 'foulard'};

const _skins = [
  Color(0xFFFFE0C4),
  Color(0xFFF2C29B),
  Color(0xFFD9A07A),
  Color(0xFFB47A55),
  Color(0xFF7D5038),
];
const _hairColors = [
  Color(0xFF2E2420),
  Color(0xFF6B4226),
  Color(0xFFC68E3F),
  Color(0xFFE8C26A),
  Color(0xFFA33A2A),
];
const _clothesColors = [
  Color(0xFF7FA7C9),
  Color(0xFF8FBF9F),
  Color(0xFFA99BD1),
  Color(0xFFE8B07A),
  Color(0xFFE3A1B4),
  Color(0xFFE76F51),
];
const _backgrounds = [
  Color(0xFFEAF3FA),
  Color(0xFFE8F4EC),
  Color(0xFFFFF6DE),
  Color(0xFFFDECEF),
  Color(0xFFF0ECFA),
  Color(0xFFFFFFFF),
];

/// Un calque PNG, coloré par [tint] s'il est donné (calques dessinés en
/// blanc : `modulate` leur donne exactement la couleur choisie).
Widget _layer(String name, [Color? tint]) => Image.asset(
  '$_dir/$name.webp',
  color: tint,
  colorBlendMode: tint == null ? null : BlendMode.modulate,
  fit: BoxFit.contain,
  gaplessPlayback: true,
);

/// Créateur d'avatar pour les parents qui ne veulent pas de photo : visage,
/// peau, yeux, bouche, cheveux, vêtement, accessoire, taches de rousseur et
/// fond, avec un aperçu en direct. Le résultat est exporté en PNG
/// (RepaintBoundary) et enregistré comme l'avatar photo.
class AvatarCreatorScreen extends StatefulWidget {
  const AvatarCreatorScreen({super.key});

  @override
  State<AvatarCreatorScreen> createState() => _AvatarCreatorScreenState();
}

class _AvatarCreatorScreenState extends State<AvatarCreatorScreen> {
  /// Côté de l'aperçu à l'écran.
  static const double _previewSize = 220;

  final _boundary = GlobalKey();
  final _random = Random();

  String _face = 'rond';
  Color _skin = _skins[1];
  String _eye = 'rond';
  String _mouth = 'sourire';
  String _hair = 'court';
  Color _hairColor = _hairColors[1];
  String _clothing = 'tshirt';
  Color _clothesColor = _clothesColors[0];
  String _accessory = '';
  bool _freckles = false;
  Color _background = _backgrounds[0];
  bool _saving = false;

  /// Le foulard prend la couleur du vêtement, les cheveux la leur.
  Color _hairTint(String hair) =>
      hair == 'foulard' ? _clothesColor : _hairColor;

  void _randomize() {
    T pick<T>(List<T> list) => list[_random.nextInt(list.length)];
    setState(() {
      _face = pick(_faces);
      _skin = pick(_skins);
      _eye = pick(_eyes);
      _mouth = pick(_mouths);
      _hair = pick(_hairs);
      _hairColor = pick(_hairColors);
      _clothing = pick(_clothes);
      _clothesColor = pick(_clothesColors);
      _accessory = pick(_accessories);
      _freckles = _random.nextInt(4) == 0;
      _background = pick(_backgrounds);
    });
  }

  /// Exporte l'aperçu en PNG de 400 × 400 px.
  Future<void> _use() async {
    setState(() => _saving = true);
    try {
      final boundary =
          _boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage(
        pixelRatio: avatarPhotoSize / _previewSize,
      );
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) throw StateError('Image vide');
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop('data:image/png;base64,${base64Encode(data.buffer.asUint8List())}');
    } catch (error) {
      debugPrint('Export de l\'avatar impossible : $error');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('parent.photoError'.tr())));
    }
  }

  /// Le visage seul (pour les petits aperçus des choix).
  List<Widget> _faceOnly() => [
    _layer('face_$_face', _skin),
    _layer('cheeks'),
    _layer('eyes_$_eye'),
    _layer('mouth_$_mouth'),
  ];

  /// L'avatar complet, calque par calque.
  Widget _avatar() {
    return ColoredBox(
      color: _background,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_hairsWithBack.contains(_hair))
            _layer('hair_${_hair}_back', _hairTint(_hair)),
          _layer('face_$_face', _skin),
          _layer('clothes_$_clothing', _clothesColor),
          _layer('cheeks'),
          if (_freckles) _layer('freckles'),
          _layer('eyes_$_eye'),
          _layer('mouth_$_mouth'),
          if (_hair.isNotEmpty) _layer('hair_$_hair', _hairTint(_hair)),
          if (_accessory.isNotEmpty) _layer('acc_$_accessory'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final none = Icon(Icons.block, color: theme.colorScheme.outline);

    return Scaffold(
      appBar: AppBar(
        title: Text('profile.creator_title'.tr()),
        actions: [
          IconButton(
            tooltip: 'profile.creator_random'.tr(),
            icon: const Icon(Icons.casino_outlined),
            onPressed: _randomize,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 16),
            // Aperçu en direct, affiché en rond comme partout dans l'app.
            Center(
              child: ClipOval(
                child: RepaintBoundary(
                  key: _boundary,
                  child: SizedBox.square(
                    dimension: _previewSize,
                    child: _avatar(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Section(
                    title: 'profile.creator_face'.tr(),
                    children: [
                      for (final f in _faces)
                        _Option(
                          label: 'profile.creator_face_$f'.tr(),
                          selected: _face == f,
                          onTap: () => setState(() => _face = f),
                          child: _layer('face_$f', _skin),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_skin'.tr(),
                    children: [
                      for (final c in _skins)
                        _Option(
                          label: 'profile.creator_skin'.tr(),
                          selected: _skin == c,
                          color: c,
                          onTap: () => setState(() => _skin = c),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_eyes'.tr(),
                    children: [
                      for (final e in _eyes)
                        _Option(
                          label: 'profile.creator_eyes_$e'.tr(),
                          selected: _eye == e,
                          onTap: () => setState(() => _eye = e),
                          child: Stack(
                            children: [
                              _layer('face_$_face', _skin),
                              _layer('eyes_$e'),
                            ],
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_mouth'.tr(),
                    children: [
                      for (final m in _mouths)
                        _Option(
                          label: 'profile.creator_mouth_$m'.tr(),
                          selected: _mouth == m,
                          onTap: () => setState(() => _mouth = m),
                          child: Stack(
                            children: [
                              _layer('face_$_face', _skin),
                              _layer('mouth_$m'),
                            ],
                          ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_hair'.tr(),
                    children: [
                      for (final h in _hairs)
                        _Option(
                          label: h.isEmpty
                              ? 'profile.creator_none'.tr()
                              : 'profile.creator_hair_$h'.tr(),
                          selected: _hair == h,
                          onTap: () => setState(() => _hair = h),
                          child: h.isEmpty
                              ? none
                              : Stack(
                                  children: [
                                    if (_hairsWithBack.contains(h))
                                      _layer('hair_${h}_back', _hairTint(h)),
                                    ..._faceOnly(),
                                    _layer('hair_$h', _hairTint(h)),
                                  ],
                                ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_hair_color'.tr(),
                    children: [
                      for (final c in _hairColors)
                        _Option(
                          label: 'profile.creator_hair_color'.tr(),
                          selected: _hairColor == c,
                          color: c,
                          onTap: () => setState(() => _hairColor = c),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_clothes'.tr(),
                    children: [
                      for (final c in _clothes)
                        _Option(
                          label: 'profile.creator_clothes_$c'.tr(),
                          selected: _clothing == c,
                          onTap: () => setState(() => _clothing = c),
                          child: _layer('clothes_$c', _clothesColor),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_clothes_color'.tr(),
                    children: [
                      for (final c in _clothesColors)
                        _Option(
                          label: 'profile.creator_clothes_color'.tr(),
                          selected: _clothesColor == c,
                          color: c,
                          onTap: () => setState(() => _clothesColor = c),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_accessory'.tr(),
                    children: [
                      for (final a in _accessories)
                        _Option(
                          label: a.isEmpty
                              ? 'profile.creator_none'.tr()
                              : 'profile.creator_acc_$a'.tr(),
                          selected: _accessory == a,
                          onTap: () => setState(() => _accessory = a),
                          child: a.isEmpty
                              ? none
                              : Stack(
                                  children: [..._faceOnly(), _layer('acc_$a')],
                                ),
                        ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_freckles'.tr(),
                    children: [
                      _Option(
                        label: 'profile.creator_none'.tr(),
                        selected: !_freckles,
                        onTap: () => setState(() => _freckles = false),
                        child: none,
                      ),
                      _Option(
                        label: 'profile.creator_freckles'.tr(),
                        selected: _freckles,
                        onTap: () => setState(() => _freckles = true),
                        child: Stack(
                          children: [..._faceOnly(), _layer('freckles')],
                        ),
                      ),
                    ],
                  ),
                  _Section(
                    title: 'profile.creator_background'.tr(),
                    children: [
                      for (final c in _backgrounds)
                        _Option(
                          label: 'profile.creator_background'.tr(),
                          selected: _background == c,
                          color: c,
                          onTap: () => setState(() => _background = c),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: BigButton(
                label: 'profile.creator_use'.tr(),
                icon: Icons.check,
                onPressed: _saving ? null : _use,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Une catégorie : son titre et ses choix.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 10, children: children),
        ],
      ),
    );
  }
}

/// Un grand rond à toucher : un aperçu du calque, ou une couleur.
class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
    this.child,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Container(
            width: 64,
            height: 64,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: color ?? const Color(0xFFEAF3FA),
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? scheme.primary : Colors.black12,
                width: selected ? 4 : 1,
              ),
            ),
            child: child == null ? null : Center(child: child),
          ),
        ),
      ),
    );
  }
}
