import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/tts_service.dart';
import '../../../core/voice_player.dart';
import '../../boards/train_page.dart';
import '../../counting/train_widgets.dart';
import '../../settings/settings_provider.dart';
import '../game_finish.dart';
import '../game_strings.dart';
import '../game_type.dart';
import '../guide/game_guide.dart';
import '../widgets/game_widgets.dart';
import 'music_data.dart';
import 'music_player.dart';

/// Ce que l'enfant fait dans le coin musique, avec l'instrument choisi.
enum MusicMode {
  free(Icons.touch_app_rounded),
  repeat(Icons.replay_rounded),
  rhymes(Icons.music_note_rounded);

  const MusicMode(this.icon);

  final IconData icon;

  /// Clé du nom du mode (module `games`).
  String get labelKey => 'music.modes.$name';
}

/// Le coin musique : l'enfant choisit un instrument (xylophone, piano,
/// flûte ou percussions), puis joue librement, à « Répète après moi » (au
/// niveau [level]) ou aux comptines, où il joue toujours juste.
class MusicScreen extends ConsumerStatefulWidget {
  const MusicScreen({
    super.key,
    required this.level,
    required this.strings,
    required this.onBack,
    this.initialMode = MusicMode.free,
    this.initialInstrument = Instrument.xylophone,
  });

  final int level;
  final GameStrings strings;
  final VoidCallback onBack;
  final MusicMode initialMode;
  final Instrument initialInstrument;

  @override
  ConsumerState<MusicScreen> createState() => _MusicScreenState();
}

class _MusicScreenState extends ConsumerState<MusicScreen> {
  late MusicMode _mode = widget.initialMode;
  late Instrument _instrument = widget.initialInstrument;

  /// Change à chaque « Rejouer » de « Répète après moi ».
  int _repeatRound = 0;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(musicPlayerProvider).preload(_instrument));
  }

  void _setMode(MusicMode mode) {
    if (mode == _mode) return;
    ref.read(ttsServiceProvider).stop();
    setState(() {
      _mode = mode;
      // Pas de comptine aux percussions : on reprend le xylophone.
      if (mode == MusicMode.rhymes && !_instrument.melodic) {
        _setInstrumentState(Instrument.xylophone);
      }
    });
  }

  void _setInstrument(Instrument instrument) {
    if (instrument == _instrument) return;
    ref.read(ttsServiceProvider).stop();
    setState(() => _setInstrumentState(instrument));
  }

  void _setInstrumentState(Instrument instrument) {
    _instrument = instrument;
    unawaited(ref.read(musicPlayerProvider).preload(instrument));
  }

  String? get _bubble => switch (_mode) {
    MusicMode.repeat => null,
    MusicMode.rhymes => widget.strings.get('music.bubbles.rhymes'),
    MusicMode.free => widget.strings.get(
      _instrument.melodic ? 'music.bubbles.free' : 'music.bubbles.percussion',
    ),
  };

  @override
  Widget build(BuildContext context) {
    // Garde le lecteur ouvert tant que l'écran est affiché.
    ref.watch(musicPlayerProvider);
    final strings = widget.strings;
    final direction = strings.language == 'ar'
        ? TextDirection.rtl
        : TextDirection.ltr;

    return TrainPage(
      title: strings.get('music.title'),
      bubble: _bubble,
      onBack: widget.onBack,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Directionality(
              textDirection: direction,
              // Sur tablette, modes et instruments tiennent sur une ligne.
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 24,
                runSpacing: 8,
                children: [
                  _Pills(
                    children: [
                      for (final mode in MusicMode.values)
                        TrainPill(
                          label: strings.get(mode.labelKey),
                          icon: mode.icon,
                          selected: mode == _mode,
                          onTap: () => _setMode(mode),
                        ),
                    ],
                  ),
                  _Pills(
                    children: [
                      for (final instrument in Instrument.values)
                        if (_mode != MusicMode.rhymes || instrument.melodic)
                          TrainPill(
                            label: strings.get(instrument.labelKey),
                            icon: instrument.icon,
                            selected: instrument == _instrument,
                            onTap: () => _setInstrument(instrument),
                          ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: switch (_mode) {
              MusicMode.free => _FreePlay(
                key: ValueKey(_instrument),
                instrument: _instrument,
                strings: strings,
              ),
              MusicMode.repeat => _RepeatGame(
                key: ValueKey('repeat_${_instrument.name}_$_repeatRound'),
                instrument: _instrument,
                level: widget.level,
                strings: strings,
                onReplay: () => setState(() => _repeatRound++),
                onBack: () => _setMode(MusicMode.free),
              ),
              MusicMode.rhymes => _Rhymes(
                key: ValueKey(_instrument),
                instrument: _instrument,
                strings: strings,
              ),
            },
          ),
        ],
      ),
    );
  }
}

class _Pills extends StatelessWidget {
  const _Pills({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: children,
  );
}

/// L'instrument à l'écran : xylophone, piano, flûte ou percussions. Un son
/// s'allume quand il joue.
class InstrumentView extends ConsumerWidget {
  const InstrumentView({
    super.key,
    required this.instrument,
    required this.lit,
    required this.onNote,
    required this.strings,
    this.enabled = true,
    this.noteKeys,
  });

  final Instrument instrument;

  /// Sons allumés.
  final Set<int> lit;
  final ValueChanged<int> onNote;

  /// Pour dire le nom des notes (TalkBack).
  final GameStrings strings;
  final bool enabled;

  /// Pour que la mascotte sache où sont les sons.
  final List<GlobalKey>? noteKeys;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final animated = ref.watch(
      settingsProvider.select((s) => s.animationsActives),
    );
    final sounds = [
      for (var i = 0; i < instrument.soundCount; i++)
        _Sound(
          index: i,
          key: noteKeys?[i],
          label: strings.get(
            instrument.melodic
                ? XyloNote.values[i].nameKey
                : Percussion.values[i].nameKey,
          ),
          lit: lit.contains(i),
          onPressed: enabled ? () => onNote(i) : null,
        ),
    ];
    // Toujours du grave (à gauche) à l'aigu, même en arabe : c'est un
    // instrument.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: switch (instrument) {
        Instrument.xylophone => _Xylophone(sounds: sounds, animated: animated),
        Instrument.piano => _Piano(sounds: sounds, animated: animated),
        Instrument.flute => _Flute(sounds: sounds, animated: animated),
        Instrument.percussion => _Percussions(
          sounds: sounds,
          animated: animated,
        ),
      },
    );
  }
}

/// Un son de l'instrument : sa place, son nom et son état.
class _Sound {
  const _Sound({
    required this.index,
    required this.key,
    required this.label,
    required this.lit,
    required this.onPressed,
  });

  final int index;
  final GlobalKey? key;
  final String label;
  final bool lit;
  final VoidCallback? onPressed;

  Color get noteColor => XyloNote.values[index].color;

  /// Rend [child] touchable : le son part dès que le doigt touche.
  Widget touch({required Widget child}) => Semantics(
    key: key,
    button: true,
    label: label,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: onPressed == null ? null : (_) => onPressed!(),
      child: child,
    ),
  );
}

Duration _flash(bool animated) => Duration(milliseconds: animated ? 120 : 0);

/// Le xylophone : 8 lames colorées, de la plus longue (do) à la plus
/// courte (do aigu).
class _Xylophone extends StatelessWidget {
  const _Xylophone({required this.sounds, required this.animated});

  final List<_Sound> sounds;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final count = sounds.length;
        final width = min(
          (constraints.maxWidth - gap * (count - 1)) / count,
          110.0,
        );
        final height = min(constraints.maxHeight, 420.0);
        return Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final sound in sounds) ...[
                if (sound.index > 0) const SizedBox(width: gap),
                sound.touch(
                  child: _Bar(
                    color: sound.noteColor,
                    width: width,
                    height: height * (1 - sound.index * 0.05),
                    lit: sound.lit,
                    animated: animated,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.color,
    required this.width,
    required this.height,
    required this.lit,
    required this.animated,
  });

  final Color color;
  final double width;
  final double height;
  final bool lit;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final nail = min(width * 0.22, height * 0.16);
    return AnimatedScale(
      scale: lit ? 1.05 : 1,
      duration: _flash(animated),
      child: AnimatedContainer(
        duration: _flash(animated),
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: lit ? Color.lerp(color, Colors.white, 0.35) : color,
          borderRadius: BorderRadius.circular(width * 0.3),
          border: Border.all(
            color: lit ? Colors.white : Colors.black.withValues(alpha: 0.08),
            width: lit ? 4 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: lit ? 0.7 : 0.3),
              blurRadius: lit ? 20 : 6,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Les deux clous qui tiennent la lame. Leur taille suit la lame
            // (téléphone en paysage : lames courtes).
            for (var i = 0; i < 2; i++)
              Padding(
                padding: EdgeInsets.symmetric(
                  vertical: min(14.0, height * 0.08),
                ),
                child: Container(
                  width: nail,
                  height: nail,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.75),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Le piano : 8 touches blanches avec la couleur de leur note en bas. Les
/// touches noires sont dessinées, mais c'est la touche blanche dessous qui
/// joue (pas de note en trop pour l'enfant).
class _Piano extends StatelessWidget {
  const _Piano({required this.sounds, required this.animated});

  final List<_Sound> sounds;
  final bool animated;

  /// Touches noires entre do-ré, ré-mi, fa-sol, sol-la et la-si.
  static const _blackAfter = [0, 1, 3, 4, 5];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 4.0;
        final count = sounds.length;
        final keyWidth = min(
          (constraints.maxWidth - gap * (count - 1)) / count,
          100.0,
        );
        final height = min(constraints.maxHeight, 360.0);
        final total = keyWidth * count + gap * (count - 1);
        final blackWidth = keyWidth * 0.56;
        return Center(
          child: SizedBox(
            width: total,
            height: height,
            child: Stack(
              children: [
                Row(
                  children: [
                    for (final sound in sounds) ...[
                      if (sound.index > 0) const SizedBox(width: gap),
                      sound.touch(
                        child: _WhiteKey(
                          color: sound.noteColor,
                          width: keyWidth,
                          height: height,
                          lit: sound.lit,
                          animated: animated,
                        ),
                      ),
                    ],
                  ],
                ),
                for (final i in _blackAfter)
                  Positioned(
                    left: (i + 1) * (keyWidth + gap) - gap / 2 - blackWidth / 2,
                    top: 0,
                    width: blackWidth,
                    height: height * 0.56,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFF2E3A45),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(8),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.25),
                              blurRadius: 4,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WhiteKey extends StatelessWidget {
  const _WhiteKey({
    required this.color,
    required this.width,
    required this.height,
    required this.lit,
    required this.animated,
  });

  final Color color;
  final double width;
  final double height;
  final bool lit;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    final dot = min(width * 0.42, height * 0.14);
    return AnimatedContainer(
      duration: _flash(animated),
      width: width,
      height: height,
      // La touche enfoncée descend un peu.
      transform: Matrix4.translationValues(0, lit ? 4 : 0, 0),
      padding: EdgeInsets.only(bottom: min(16.0, height * 0.06)),
      alignment: Alignment.bottomCenter,
      decoration: BoxDecoration(
        color: lit ? Color.lerp(color, Colors.white, 0.55) : Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        border: Border.all(color: const Color(0xFFCBD2DC), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: lit ? 0.06 : 0.14),
            blurRadius: lit ? 2 : 6,
            offset: Offset(0, lit ? 1 : 5),
          ),
        ],
      ),
      child: Container(
        width: dot,
        height: dot,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

/// La flûte : un long tube argenté avec 8 trous colorés ; un trou touché
/// se remplit de sa couleur. Sur un écran en hauteur (téléphone), la
/// flûte se tient debout, l'embouchure en haut : les trous sont plus
/// grands sous le doigt.
class _Flute extends StatelessWidget {
  const _Flute({required this.sounds, required this.animated});

  final List<_Sound> sounds;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = sounds.length;
        // Taille des trous pour une flûte de [length], dans [room] de large.
        double holeFor(double length, double room) => max(
          16.0,
          min(min((length * 0.88 - 16) / count - 8, room * 0.6), 84.0),
        );
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        // Debout ou couchée : là où les trous sont les plus grands.
        final upright = holeFor(min(h, 980), w) > holeFor(min(w, 980), h);
        final length = min(upright ? h : w, 980.0);
        final room = upright ? w : h;
        final mouth = length * 0.12;
        final cell = (length - mouth - 16) / count;
        final hole = holeFor(length, room);
        final thickness = hole + 32;
        return Center(
          child: Container(
            width: upright ? thickness : length,
            height: upright ? length : thickness,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(thickness / 2),
              gradient: LinearGradient(
                begin: upright ? Alignment.centerLeft : Alignment.topCenter,
                end: upright ? Alignment.centerRight : Alignment.bottomCenter,
                colors: const [Color(0xFFF2F4F8), Color(0xFFC3CBD8)],
              ),
              border: Border.all(color: const Color(0xFFA8B2C2), width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Flex(
              direction: upright ? Axis.vertical : Axis.horizontal,
              children: [
                // L'embouchure, où l'on souffle.
                SizedBox(
                  width: upright ? thickness : mouth,
                  height: upright ? mouth : thickness,
                  child: Center(
                    child: Container(
                      width: upright ? hole * 0.42 : mouth * 0.42,
                      height: upright ? mouth * 0.42 : hole * 0.42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF5B6675),
                        borderRadius: BorderRadius.circular(hole),
                      ),
                    ),
                  ),
                ),
                for (final sound in sounds)
                  SizedBox(
                    width: upright ? thickness : cell,
                    height: upright ? cell : thickness,
                    child: sound.touch(
                      child: Center(
                        child: _Hole(
                          color: sound.noteColor,
                          size: hole,
                          lit: sound.lit,
                          animated: animated,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Hole extends StatelessWidget {
  const _Hole({
    required this.color,
    required this.size,
    required this.lit,
    required this.animated,
  });

  final Color color;
  final double size;
  final bool lit;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: _flash(animated),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit ? color : const Color(0xFF3A4452),
        border: Border.all(color: color, width: max(4, size * 0.12)),
        boxShadow: [
          if (lit)
            BoxShadow(
              color: color.withValues(alpha: 0.7),
              blurRadius: 18,
              spreadRadius: 2,
            ),
        ],
      ),
    );
  }
}

/// Les percussions : tambour, tambourin, maracas et triangle.
class _Percussions extends StatelessWidget {
  const _Percussions({required this.sounds, required this.animated});

  final List<_Sound> sounds;
  final bool animated;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 14.0;
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        // La plus grande taille, en une ligne de 4 ou en 2 × 2.
        double fit(double label) => max(
          min((w - 3 * gap) / 4, h - label),
          min((w - gap) / 2, (h - gap) / 2 - label),
        );
        // Le nom sous l'instrument, seulement s'il reste de la place.
        final label = fit(30) >= 80 ? 30.0 : 0.0;
        final size = fit(label).clamp(28.0, 240.0);
        return Center(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            alignment: WrapAlignment.center,
            children: [
              for (final sound in sounds)
                SizedBox(
                  width: size,
                  child: sound.touch(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          // Le coup fait trembler l'instrument.
                          scale: sound.lit ? 0.92 : 1,
                          duration: Duration(milliseconds: animated ? 90 : 0),
                          child: _PercussionPad(
                            kind: Percussion.values[sound.index],
                            size: size,
                            lit: sound.lit,
                          ),
                        ),
                        if (label > 0)
                          SizedBox(
                            height: label,
                            child: Center(
                              child: Text(
                                sound.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: TrainColors.ink,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PercussionPad extends StatelessWidget {
  const _PercussionPad({
    required this.kind,
    required this.size,
    required this.lit,
  });

  final Percussion kind;
  final double size;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.lerp(kind.color, Colors.white, lit ? 0.55 : 0.78),
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(
          color: lit ? kind.color : Colors.white,
          width: lit ? 5 : 3,
        ),
        boxShadow: [
          BoxShadow(
            color: kind.color.withValues(alpha: lit ? 0.6 : 0.25),
            blurRadius: lit ? 18 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: CustomPaint(painter: _PercussionPainter(kind)),
    );
  }
}

/// Dessine chaque percussion, simplement.
class _PercussionPainter extends CustomPainter {
  const _PercussionPainter(this.kind);

  final Percussion kind;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final fill = Paint()..color = kind.color;
    final ink = Paint()
      ..color = TrainColors.ink.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = s * 0.035;
    const skin = Color(0xFFFFF8E6);
    switch (kind) {
      case Percussion.tambour:
        canvas.drawCircle(c, s * 0.34, fill);
        canvas.drawCircle(c, s * 0.27, Paint()..color = skin);
      case Percussion.tambourin:
        canvas.drawCircle(c, s * 0.3, Paint()..color = skin);
        canvas.drawCircle(
          c,
          s * 0.3,
          Paint()
            ..color = const Color(0xFFB07A4A)
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.07,
        );
        // Les grelots autour.
        for (var i = 0; i < 6; i++) {
          final a = i * pi / 3 + pi / 6;
          canvas.drawCircle(
            c + Offset(cos(a), sin(a)) * s * 0.3,
            s * 0.055,
            fill,
          );
        }
      case Percussion.maracas:
        for (final side in [-1.0, 1.0]) {
          canvas.save();
          canvas.translate(c.dx + side * s * 0.14, c.dy);
          canvas.rotate(side * 0.35);
          canvas.drawLine(
            Offset(0, s * 0.08),
            Offset(0, s * 0.36),
            ink..strokeWidth = s * 0.06,
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(0, -s * 0.1),
              width: s * 0.26,
              height: s * 0.34,
            ),
            fill,
          );
          canvas.restore();
        }
      case Percussion.triangle:
        final top = c + Offset(0, -s * 0.3);
        final left = c + Offset(-s * 0.28, s * 0.22);
        final right = c + Offset(s * 0.28, s * 0.22);
        final steel = Paint()
          ..color = kind.color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = s * 0.06;
        // Ouvert en haut à gauche, comme un vrai triangle.
        canvas.drawLine(top + Offset(-s * 0.03, s * 0.05), left, steel);
        canvas.drawLine(left, right, steel);
        canvas.drawLine(right, top, steel);
        // La baguette.
        canvas.drawLine(
          c + Offset(s * 0.06, s * 0.36),
          c + Offset(s * 0.36, s * 0.02),
          ink..strokeWidth = s * 0.035,
        );
    }
  }

  @override
  bool shouldRepaint(_PercussionPainter oldDelegate) =>
      oldDelegate.kind != kind;
}

/// Allume un son un court instant.
mixin _LitNotes<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final Set<int> lit = {};
  final List<Timer> _timers = [];

  void light(int note, {Duration time = const Duration(milliseconds: 280)}) {
    setState(() => lit.add(note));
    _timers.add(
      Timer(time, () {
        if (mounted) setState(() => lit.remove(note));
      }),
    );
  }

  void play(Instrument instrument, int note) {
    // Les percussions vibrent plus fort, comme un coup.
    if (instrument.melodic) {
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.mediumImpact();
    }
    unawaited(ref.read(musicPlayerProvider).play(instrument, note));
    light(note);
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }
}

/// Jeu libre : chaque son joue sa note.
class _FreePlay extends ConsumerStatefulWidget {
  const _FreePlay({super.key, required this.instrument, required this.strings});

  final Instrument instrument;
  final GameStrings strings;

  @override
  ConsumerState<_FreePlay> createState() => _FreePlayState();
}

class _FreePlayState extends ConsumerState<_FreePlay> with _LitNotes {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: InstrumentView(
        instrument: widget.instrument,
        lit: lit,
        onNote: (note) => play(widget.instrument, note),
        strings: widget.strings,
      ),
    );
  }
}

/// Comptines : n'importe quelle note fait avancer la mélodie d'une note,
/// et c'est la bonne qui s'allume. L'enfant joue toujours juste.
class _Rhymes extends ConsumerStatefulWidget {
  const _Rhymes({super.key, required this.instrument, required this.strings});

  final Instrument instrument;
  final GameStrings strings;

  @override
  ConsumerState<_Rhymes> createState() => _RhymesState();
}

class _RhymesState extends ConsumerState<_Rhymes> with _LitNotes {
  Melody _melody = melodies.first;
  int _position = 0;

  void _choose(Melody melody) => setState(() {
    _melody = melody;
    _position = 0;
  });

  void _onNote(int _) {
    play(widget.instrument, _melody.notes[_position]);
    final next = _position + 1;
    if (next >= _melody.notes.length) {
      // Toute la comptine jouée : bravo, et on recommence.
      unawaited(ref.read(voicePlayerProvider).playSuccess());
      ref
          .read(ttsServiceProvider)
          .speak(
            widget.strings.get('music.rhyme_done'),
            widget.strings.language,
          );
    }
    setState(() => _position = next % _melody.notes.length);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _position / _melody.notes.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final melody in melodies)
                TrainPill(
                  label: widget.strings.get(melody.titleKey),
                  selected: melody == _melody,
                  onTap: () => _choose(melody),
                ),
            ],
          ),
          const SizedBox(height: 12),
          RailProgress(progress: progress),
          const SizedBox(height: 12),
          Expanded(
            child: InstrumentView(
              instrument: widget.instrument,
              lit: lit,
              onNote: _onNote,
              strings: widget.strings,
            ),
          ),
        ],
      ),
    );
  }
}

/// « Répète après moi » : l'app joue 2, 3 puis 4 sons en les allumant
/// (notes, ou rythme aux percussions), l'enfant les rejoue dans l'ordre.
/// Une erreur : pas de son d'erreur, l'app rejoue la série.
class _RepeatGame extends ConsumerStatefulWidget {
  const _RepeatGame({
    super.key,
    required this.instrument,
    required this.level,
    required this.strings,
    required this.onReplay,
    required this.onBack,
  });

  final Instrument instrument;
  final int level;
  final GameStrings strings;
  final VoidCallback onReplay;
  final VoidCallback onBack;

  @override
  ConsumerState<_RepeatGame> createState() => _RepeatGameState();
}

class _RepeatGameState extends ConsumerState<_RepeatGame> with _LitNotes {
  final Random _random = Random();
  final Stopwatch _stopwatch = Stopwatch()..start();
  late final List<GlobalKey> _noteKeys = List.generate(
    widget.instrument.soundCount,
    (_) => GlobalKey(),
  );
  late final List<List<int>> _rounds = buildRepeatRounds(
    level: widget.level,
    random: _random,
    soundCount: widget.instrument.soundCount,
  );

  int _round = 0;
  int _input = 0;
  int _score = 0;
  bool _firstTry = true;

  /// L'app joue la série : l'enfant écoute.
  bool _listening = true;
  bool _tryAgain = false;

  /// Incrémenté pour arrêter une série en cours (quitter, rejouer).
  int _token = 0;
  GameResult? _result;

  List<int> get _notes => _rounds[_round];
  String get _language => widget.strings.language;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _token++;
    super.dispose();
  }

  Future<void> _start() async {
    final tts = ref.read(ttsServiceProvider);
    await tts.speak(
      widget.strings.get(
        widget.instrument.melodic
            ? 'music.repeat_instruction'
            : 'music.repeat_rhythm_instruction',
      ),
      _language,
    );
    await tts.waitUntilDone();
    await _playRound();
  }

  /// L'app joue la série en allumant les sons.
  Future<void> _playRound() async {
    final token = ++_token;
    if (!mounted) return;
    setState(() {
      _listening = true;
      _input = 0;
    });
    final tempo = repeatTempoForLevel(widget.level);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    for (final note in _notes) {
      if (!mounted || token != _token) return;
      unawaited(ref.read(musicPlayerProvider).play(widget.instrument, note));
      light(note, time: tempo * 0.7);
      await Future<void>.delayed(tempo);
    }
    if (!mounted || token != _token) return;
    setState(() => _listening = false);
  }

  void _onNote(int note) {
    if (_listening || _result != null) return;
    play(widget.instrument, note);
    if (note != _notes[_input]) {
      // Pas de son d'erreur : la voix invite à réécouter.
      setState(() {
        _firstTry = false;
        _tryAgain = true;
        _listening = true;
      });
      ref
          .read(ttsServiceProvider)
          .speak(widget.strings.get('music.listen_again'), _language);
      Timer(const Duration(milliseconds: 1400), () {
        if (mounted) _playRound();
      });
      return;
    }
    setState(() => _input++);
    if (_input < _notes.length) return;

    // Série réussie.
    if (_firstTry) _score++;
    setState(() {
      _listening = true;
      _tryAgain = false;
    });
    ref
        .read(ttsServiceProvider)
        .speak(widget.strings.praise(_random), _language);
    Timer(const Duration(milliseconds: 1300), () {
      if (!mounted) return;
      if (_round + 1 >= _rounds.length) {
        unawaited(_finish());
        return;
      }
      setState(() {
        _round++;
        _firstTry = true;
      });
      _playRound();
    });
  }

  Future<void> _finish() async {
    _stopwatch.stop();
    final result = await finishGame(
      ref,
      game: GameType.music,
      level: widget.level,
      score: _score,
      total: _rounds.length,
      duration: _stopwatch.elapsed,
    );
    if (!mounted) return;
    setState(() => _result = result);
    unawaited(ref.read(voicePlayerProvider).playApplause());
    await showNewStickers(context, result.newStickers);
  }

  /// La main de la mascotte touche le prochain son à jouer.
  GuideDemo? _guide() {
    if (_listening || _result != null) return null;
    final rect = globalRectOf(_noteKeys[_notes[_input]]);
    return rect == null ? null : GuideDemo.tap(rect);
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (result != null) {
      return GameEndView(
        result: result,
        onReplay: widget.onReplay,
        onBack: widget.onBack,
      );
    }
    final theme = Theme.of(context);
    final instruction = _listening
        ? widget.strings.get('music.listen')
        : widget.strings.get('music.your_turn');
    final direction = _language == 'ar' ? TextDirection.rtl : TextDirection.ltr;
    final ink = theme.brightness == Brightness.dark
        ? Colors.white
        : TrainColors.violet;
    // Les sons de la série : notes pleines quand ils sont joués.
    Widget series(double size) => Semantics(
      label: '$_input / ${_notes.length}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _notes.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                i < _input ? Icons.music_note_rounded : Icons.circle_outlined,
                size: size,
                color: ink,
              ),
            ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // Petit écran (téléphone en paysage) : consigne et série sur une
        // seule ligne, pour laisser la place à l'instrument.
        final compact = constraints.maxHeight < 330;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            children: [
              if (compact)
                Directionality(
                  textDirection: direction,
                  child: Row(
                    children: [
                      GuideMascot(size: 40, onTap: _playRound),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          instruction,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: ink,
                          ),
                        ),
                      ),
                      series(24),
                    ],
                  ),
                )
              else ...[
                Row(
                  children: [
                    GuideMascot(size: 56, onTap: _playRound),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SpeechBubble(
                        title: instruction,
                        subtitle: _tryAgain
                            ? widget.strings.get('music.listen_again')
                            : null,
                        textDirection: direction,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                series(30),
              ],
              const SizedBox(height: 4),
              RailProgress(progress: _round / _rounds.length),
              SizedBox(height: compact ? 6 : 12),
              Expanded(
                child: GameGuide(
                  demo: _guide,
                  firstDelay: const Duration(seconds: 6),
                  child: InstrumentView(
                    instrument: widget.instrument,
                    lit: lit,
                    onNote: _onNote,
                    strings: widget.strings,
                    enabled: !_listening,
                    noteKeys: _noteKeys,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
