import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app/router.dart';
import '../../core/pictogram_image.dart';
import '../../core/tts_service.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/soft_dialog.dart';
import '../../data/models/mood.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/mood_repository.dart';
import '../settings/settings_provider.dart';

/// Ce qui permet de ne poser la question qu'une fois par jour et par enfant.
class MoodCheckIn {
  MoodCheckIn._();

  static String _key(String childId) => 'mood_checkin_$childId';

  /// `true` si l'enfant n'a pas encore répondu aujourd'hui.
  static bool isDue(SharedPreferences prefs, String childId) =>
      prefs.getString(_key(childId)) != Mood.dateKey(DateTime.now());

  static Future<void> markDone(SharedPreferences prefs, String childId) async {
    await prefs.setString(_key(childId), Mood.dateKey(DateTime.now()));
  }
}

/// « Comment je me sens ? » : cinq grands visages. Triste, en colère ou
/// peur : l'app propose doucement le coin calme.
class MoodCheckInScreen extends ConsumerStatefulWidget {
  const MoodCheckInScreen({super.key});

  @override
  ConsumerState<MoodCheckInScreen> createState() => _MoodCheckInScreenState();
}

class _MoodCheckInScreenState extends ConsumerState<MoodCheckInScreen> {
  static const _moods = [
    (value: moodContent, image: 'assets/pictograms/content.webp', label: 'calm.mood_content'),
    (value: moodTriste, image: 'assets/pictograms/triste.webp', label: 'calm.mood_triste'),
    (value: moodColere, image: 'assets/pictograms/en_colere.webp', label: 'calm.mood_colere'),
    (value: moodPeur, image: 'assets/pictograms/peur.webp', label: 'calm.mood_peur'),
    (value: moodFatigue, image: 'assets/pictograms/dormir.webp', label: 'calm.mood_fatigue'),
  ];

  /// Laisse le temps à la voix de dire le mot avant de quitter l'écran.
   /// Temps laissé à la voix avant de quitter l'écran. La voix arabe d'Edge
  /// est en ligne : sa première phrase met plusieurs secondes à démarrer.
  static Duration _pauseFor(String language) => language == 'ar'
      ? const Duration(milliseconds: 5000)
      : const Duration(milliseconds: 1500);

  /// L'humeur touchée (les autres cartes sont alors bloquées).
  String? _chosen;

    Future<void> _choose(String mood, String label) async {
    if (_chosen != null) return;
    setState(() => _chosen = mood);

    // Comme « Parler » : la langue du profil de l'enfant.
    final language =
        ref.read(selectedChildProvider)?.language ?? context.locale.languageCode;

    // 1. L'enregistrement d'abord : sur le web, une écriture lancée en même
    //    temps que la voix arabe (voix en ligne d'Edge) la fait abandonner.
    final child = ref.read(selectedChildProvider);
    if (child != null) {
      await MoodCheckIn.markDone(ref.read(sharedPreferencesProvider), child.id);
      await ref.read(moodRepositoryProvider)?.record(
            childId: child.id,
            mood: mood,
          );
    }
    if (!mounted) return;

    // 2. La voix ensuite, seule, pendant que l'écran reste visible.
    unawaited(ref.read(ttsServiceProvider).speak(label, language));

    // 3. On quitte l'écran une fois le mot dit.
    await Future<void>.delayed(_pauseFor(language));
    if (!mounted) return;

    if (moodsNeedingCalm.contains(mood)) {
      final yes = await showSoftDialog(
        context: context,
        title: 'calm.mood_offer_calm'.tr(),
        confirmLabel: 'calm.mood_yes'.tr(),
        cancelLabel: 'calm.mood_no'.tr(),
      );
      if (!mounted) return;
      context.go(yes ? AppRoutes.calm : AppRoutes.home);
    } else {
      context.go(AppRoutes.home);
    }
  }
  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final primary = Theme.of(context).colorScheme.primary;

    return Scaffold(
      appBar: AppBar(title: Text('calm.mood_title'.tr())),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final m in _moods)
                  SizedBox(
                    width: 160,
                    child: DecoratedBox(
                      // La carte choisie est entourée de bleu.
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: _chosen == m.value
                              ? primary
                              : Colors.transparent,
                          width: 4,
                        ),
                      ),
                      child: AppCard(
                        onTap: _chosen == null
                            ? () => _choose(m.value, m.label.tr())
                            : null,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Fond blanc : les pictogrammes ont des contours
                            // noirs (mode sombre).
                            Container(
                              height: 110,
                              width: double.infinity,
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: PictogramImage(m.image),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              m.label.tr(),
                              textAlign: TextAlign.center,
                              style: textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}