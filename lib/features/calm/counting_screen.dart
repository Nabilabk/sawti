import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/tts_service.dart';
import '../../core/widgets/big_button.dart';
import '../settings/settings_provider.dart';

/// Compte de 1 à 10 : un grand chiffre et des points qui s'allument un
/// par un. Le chiffre est dit doucement (si le son est actif).
class CountingScreen extends ConsumerStatefulWidget {
  const CountingScreen({super.key});

  @override
  ConsumerState<CountingScreen> createState() => _CountingScreenState();
}

class _CountingScreenState extends ConsumerState<CountingScreen> {
  int _n = 0;
  bool _running = false;
  int _run = 0;

  @override
  void dispose() {
    _run++;
    super.dispose();
  }

  Future<void> _count() async {
    final token = ++_run;
    final language = context.locale.languageCode;
    final tts = ref.read(ttsServiceProvider);
    setState(() {
      _running = true;
      _n = 0;
    });
    for (var i = 1; i <= 10; i++) {
      if (!mounted || token != _run) return;
      setState(() => _n = i);
      tts.speak('$i', language);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    }
    if (mounted && token == _run) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: Text('calm.counting'.tr())),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: Text(
                    _n == 0 ? '' : '$_n',
                    style: Theme.of(context)
                        .textTheme
                        .displayLarge
                        ?.copyWith(fontSize: 160, color: primary),
                  ),
                ),
              ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < 10; i++)
                    AnimatedContainer(
                      duration:
                          settings.duration(const Duration(milliseconds: 300)),
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _n
                            ? primary
                            : primary.withValues(alpha: 0.15),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 32),
              BigButton(
                label: _n == 0
                    ? 'calm.count_start'.tr()
                    : 'calm.count_again'.tr(),
                icon: Icons.play_arrow,
                onPressed: _running ? null : _count,
              ),
            ],
          ),
        ),
      ),
    );
  }
}