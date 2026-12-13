import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/sensory_settings.dart';
import '../../core/time_of_day.dart';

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
      return SensorySettings.fromMap(jsonDecode(saved) as Map<String, dynamic>);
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

  void setOngletEcrire(bool value) {
    state = state.copyWith(ongletEcrire: value);
    _save();
  }

  void setVitesseVoix(VitesseVoix value) {
    state = state.copyWith(vitesseVoix: value);
    _save();
  }

  void setModeTheme(ModeTheme value) {
    state = state.copyWith(modeTheme: value);
    _save();
  }

  /// [minutes] : heure du passage au thème clair, en minutes depuis minuit.
  void setClairDe(int minutes) {
    state = state.copyWith(clairDe: minutes % (24 * 60));
    _save();
  }

  /// [minutes] : heure du passage au thème sombre, en minutes depuis minuit.
  void setSombreDe(int minutes) {
    state = state.copyWith(sombreDe: minutes % (24 * 60));
    _save();
  }

  void setPoliceFacile(bool value) {
    state = state.copyWith(policeFacile: value);
    _save();
  }

  void setTailleTexte(TailleTexte value) {
    state = state.copyWith(tailleTexte: value);
    _save();
  }

  void setPictosSeuls(bool value) {
    state = state.copyWith(pictosSeuls: value);
    _save();
  }

  void setAppareilPartage(bool value) {
    state = state.copyWith(appareilPartage: value);
    _save();
  }

  void setChangementEnfant(ChangementEnfant value) {
    state = state.copyWith(changementEnfant: value);
    _save();
  }

  void setSonReussite(SonReussite value) {
    state = state.copyWith(sonReussite: value);
    _save();
  }

  void setPhraseReussite(PhraseReussite value) {
    state = state.copyWith(phraseReussite: value);
    _save();
  }

  void setVibration(bool value) {
    state = state.copyWith(vibration: value);
    _save();
  }

  void setBalayage(bool value) {
    state = state.copyWith(balayage: value);
    _save();
  }

  void setVitesseBalayage(num seconds) {
    state = state.copyWith(
      vitesseBalayage: SensorySettings.vitesseValide(seconds),
    );
    _save();
  }

  void setEcranVeille(bool value) {
    state = state.copyWith(ecranVeille: value);
    _save();
  }

  void setBonneNuit(bool value) {
    state = state.copyWith(bonneNuit: value);
    _save();
  }

  /// [minutes] : heure du coucher, en minutes depuis minuit.
  void setHeureCoucher(int minutes) {
    state = state.copyWith(heureCoucher: minutes % (24 * 60));
    _save();
  }

  /// Remplace toute la fiche d'un coup (configuration intelligente).
  void replaceAll(SensorySettings value) {
    state = value;
    _save();
  }

  void setCameraMiroir(bool value) {
    state = state.copyWith(cameraMiroir: value);
    _save();
  }

  void setMascotte(Mascotte value) {
    state = state.copyWith(mascotte: value);
    _save();
  }
}

/// Le provider que tout le reste de l'app va lire.
final settingsProvider = NotifierProvider<SettingsNotifier, SensorySettings>(
  SettingsNotifier.new,
);

/// Thème à afficher : clair ou sombre, selon le choix du parent et, en
/// automatique, l'heure. L'heure est vérifiée au démarrage, à chaque
/// retour dans l'app et chaque minute.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    // Recalcule quand le parent change le mode ou les heures.
    ref.watch(
      settingsProvider.select((s) => (s.modeTheme, s.clairDe, s.sombreDe)),
    );
    final timer = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
    final lifecycle = AppLifecycleListener(onResume: _refresh);
    ref.onDispose(() {
      timer.cancel();
      lifecycle.dispose();
    });
    return _compute();
  }

  ThemeMode _compute() {
    final s = ref.read(settingsProvider);
    return switch (s.modeTheme) {
      ModeTheme.clair => ThemeMode.light,
      ModeTheme.sombre => ThemeMode.dark,
      ModeTheme.auto =>
        isBetween(DateTime.now(), s.clairDe, s.sombreDe)
            ? ThemeMode.light
            : ThemeMode.dark,
    };
  }

  void _refresh() {
    final next = _compute();
    if (next != state) state = next;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
