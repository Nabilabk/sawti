import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/widgets/app_card.dart';
import '../../core/widgets/big_button.dart';
import '../../core/widgets/empty_state.dart';
import '../settings/settings_provider.dart';

/// Les trois sons apaisants, avec leur fichier et leur icône.
enum CalmSound {
  rain('assets/sounds/rain.mp3', Icons.water_drop_outlined),
  waves('assets/sounds/waves.mp3', Icons.waves),
  whiteNoise('assets/sounds/white_noise.mp3', Icons.graphic_eq);

  const CalmSound(this.asset, this.icon);

  final String asset;
  final IconData icon;

  String get label => switch (this) {
        CalmSound.rain => 'calm.rain'.tr(),
        CalmSound.waves => 'calm.waves'.tr(),
        CalmSound.whiteNoise => 'calm.white_noise'.tr(),
      };
}

/// Sons apaisants en boucle, avec arrêt automatique et fondu du volume.
class SoundsScreen extends ConsumerStatefulWidget {
  const SoundsScreen({super.key});

  @override
  ConsumerState<SoundsScreen> createState() => _SoundsScreenState();
}

class _SoundsScreenState extends ConsumerState<SoundsScreen> {
  /// Durée du fondu du volume avant l'arrêt.
  static const _fade = Duration(seconds: 10);

  final AudioPlayer _player = AudioPlayer();
  CalmSound? _current;
  int _minutes = 5;
  Timer? _ticker;
  DateTime? _endsAt;

  @override
  void dispose() {
    _ticker?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _play(CalmSound sound) async {
    _ticker?.cancel();
    try {
      await _player.setAsset(sound.asset);
      await _player.setLoopMode(LoopMode.one);
      await _player.setVolume(ref.read(settingsProvider).volume);
    } catch (error) {
      debugPrint('Son apaisant impossible : $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('calm.sound_error'.tr())));
      }
      return;
    }
    if (!mounted) return;

    // Pas de await : en boucle, la lecture ne se termine jamais.
    unawaited(_player.play());
    _endsAt = DateTime.now().add(Duration(minutes: _minutes));
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    setState(() => _current = sound);
  }

  /// Arrête à l'heure prévue, et baisse le volume pendant les 10 dernières
  /// secondes.
  void _tick() {
    final end = _endsAt;
    if (end == null) return;
    final remaining = end.difference(DateTime.now());
    if (remaining <= Duration.zero) {
      _stop();
      return;
    }
    if (remaining >= _fade) return;
    final base = ref.read(settingsProvider).volume;
    _player.setVolume(base * remaining.inMilliseconds / _fade.inMilliseconds);
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    _endsAt = null;
    await _player.stop();
    if (mounted) setState(() => _current = null);
  }

  @override
  Widget build(BuildContext context) {
    final soundOn = ref.watch(settingsProvider.select((s) => s.sonActive));
    final textTheme = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;

    // Son coupé dans les réglages : on ne propose pas les sons.
    if (!soundOn) {
      return Scaffold(
        appBar: AppBar(title: Text('calm.sounds'.tr())),
        body: SafeArea(
          child: EmptyState(
            message: 'calm.sound_off'.tr(),
            icon: Icons.volume_off_outlined,
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text('calm.sounds'.tr())),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            for (final sound in CalmSound.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: AppCard(
                  onTap: () => _play(sound),
                  padding: const EdgeInsets.all(24),
                  child: Row(
                    children: [
                      Icon(sound.icon, size: 48, color: primary),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(sound.label, style: textTheme.titleLarge),
                      ),
                      if (_current == sound)
                        Icon(Icons.volume_up, size: 32, color: primary),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Text('calm.timer'.tr(), style: textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                for (final m in const [2, 5, 10])
                  ButtonSegment(
                    value: m,
                    label: Text('calm.minutes'.tr(args: ['$m'])),
                  ),
              ],
              selected: {_minutes},
              // Le choix ne change pas pendant qu'un son joue.
              onSelectionChanged: _current != null
                  ? null
                  : (selection) => setState(() => _minutes = selection.first),
            ),
            if (_current != null) ...[
              const SizedBox(height: 24),
              BigButton(
                label: 'calm.stop'.tr(),
                icon: Icons.stop,
                onPressed: _stop,
              ),
            ],
          ],
        ),
      ),
    );
  }
}