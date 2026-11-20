import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/sensory_settings.dart';

/// L'instance SharedPreferences, chargée une fois dans main().
/// Elle doit être fournie au démarrage (voir main.dart).
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider doit être remplacé dans main()',
  );
});

const _settingsKey = 'sensory_settings';

/// Le "classeur" : garde la fiche et la sauvegarde à chaque changement.
class SettingsNotifier extends Notifier<SensorySettings> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  SensorySettings build() {
    final saved = _prefs.getString(_settingsKey);
    if (saved == null) return const SensorySettings();
    try {
      return SensorySettings.fromMap(
        jsonDecode(saved) as Map<String, dynamic>,
      );
    } catch (_) {
      // Données abîmées : on repart des valeurs par défaut.
      return const SensorySettings();
    }
  }

  Future<void> _save() async {
    await _prefs.setString(_settingsKey, jsonEncode(state.toMap()));
  }

  void setSonActive(bool value) {
    state = state.copyWith(sonActive: value);
    _save();
  }

  void setVolume(double value) {
    state = state.copyWith(volume: value.clamp(0.0, 1.0));
    _save();
  }

  void setAnimationsActives(bool value) {
    state = state.copyWith(animationsActives: value);
    _save();
  }

  void setTailleImages(TailleImages value) {
    state = state.copyWith(tailleImages: value);
    _save();
  }

  void setContrasteEleve(bool value) {
    state = state.copyWith(contrasteEleve: value);
    _save();
  }
    void setModeSombre(bool value) {
    state = state.copyWith(modeSombre: value);
    _save();
  }
    void setCheckinHumeur(bool value) {
    state = state.copyWith(checkinHumeur: value);
    _save();
  }
    void setModeVerrouille(bool value) {
    state = state.copyWith(modeVerrouille: value);
    _save();
  }
    void setVitesseVoix(VitesseVoix value) {
    state = state.copyWith(vitesseVoix: value);
    _save();
  }
}

/// Le provider que tout le reste de l'app va lire.
final settingsProvider =
    NotifierProvider<SettingsNotifier, SensorySettings>(SettingsNotifier.new);