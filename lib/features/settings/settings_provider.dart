import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/sensory_settings.dart';
import '../../data/repositories/child_repository.dart';
import '../../core/time_of_day.dart';

/// L'instance SharedPreferences, chargée une fois dans main().
/// Elle doit être fournie au démarrage (voir main.dart).
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    'sharedPreferencesProvider doit être remplacé dans main()',
  );
});

const _settingsKey = 'sensory_settings';

/// Réglages propres au téléphone, pas à l'enfant : le mode « appareil
/// partagé » et la façon de changer d'enfant.
const _deviceKey = 'sensory_settings_device';

/// Le dernier enfant dont les réglages ont été chargés (lu tout de suite au
/// démarrage, avant que la liste des enfants arrive).
const _lastChildKey = 'sensory_settings_last_child';

/// Vrai une fois les anciens réglages (communs à tous les enfants) donnés au
/// premier enfant ouvert après la mise à jour.
const _migratedKey = 'sensory_settings_migrated';

/// Clé des réglages de [childId] (sans enfant : l'ancienne clé commune).
String settingsKeyFor(String? childId) =>
    childId == null ? _settingsKey : '${_settingsKey}_$childId';

/// Le "classeur" : garde la fiche de l'enfant actif et la sauvegarde à
/// chaque changement. Chaque enfant a ses propres réglages (balayage, Bonne
/// nuit, taille du texte…) : changer d'enfant recharge les siens.
class SettingsNotifier extends Notifier<SensorySettings> {
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  /// L'enfant dont la fiche est affichée (`null` : aucun enfant).
  String? _childId;

  @override
  SensorySettings build() {
    String? id;
    // L'enfant actif. Si sa lecture échoue (stockage ou Firebase
    // indisponible), on garde le dernier connu.
    try {
      id = ref.watch(selectedChildProvider.select((child) => child?.id));
    } catch (_) {}
    try {
      id ??= ref.watch(selectedChildIdProvider);
    } catch (_) {}
    id ??= _prefs.getString(_lastChildKey);
    _childId = id;
    if (id != null) _prefs.setString(_lastChildKey, id);
    return _withDevice(_load(id));
  }

  SensorySettings? _decode(String? saved) {
    if (saved == null) return null;
    try {
      return SensorySettings.fromMap(jsonDecode(saved) as Map<String, dynamic>);
    } catch (_) {
      // Données abîmées : on repart des valeurs par défaut.
      return null;
    }
  }

  SensorySettings _load(String? childId) {
    final own = _decode(_prefs.getString(settingsKeyFor(childId)));
    if (own != null) return own;
    if (childId == null) return const SensorySettings();
    // Mise à jour : les anciens réglages communs vont au premier enfant
    // ouvert ; les autres enfants partent des réglages par défaut.
    if (!(_prefs.getBool(_migratedKey) ?? false)) {
      _prefs.setBool(_migratedKey, true);
      final legacy = _decode(_prefs.getString(_settingsKey));
      if (legacy != null) {
        _prefs.setString(settingsKeyFor(childId), jsonEncode(legacy.toMap()));
        return legacy;
      }
    }
    return const SensorySettings();
  }

  /// Ajoute les réglages du téléphone (communs à tous les enfants).
  SensorySettings _withDevice(SensorySettings settings) {
    final saved = _prefs.getString(_deviceKey);
    if (saved == null) return settings;
    try {
      final device = SensorySettings.fromMap(
        jsonDecode(saved) as Map<String, dynamic>,
      );
      return settings.copyWith(
        appareilPartage: device.appareilPartage,
        changementEnfant: device.changementEnfant,
      );
    } catch (_) {
      return settings;
    }
  }

  Future<void> _save() async {
    // Les deux écritures partent ensemble : le cache est à jour tout de suite.
    await Future.wait([
      _prefs.setString(settingsKeyFor(_childId), jsonEncode(state.toMap())),
      _prefs.setString(
        _deviceKey,
        jsonEncode({
          'appareilPartage': state.appareilPartage,
          'changementEnfant': state.changementEnfant.name,
        }),
      ),
    ]);
  }

  /// Les réglages enregistrés de [childId] (ceux affichés si c'est l'enfant
  /// actif).
  SensorySettings settingsFor(String childId) =>
      childId == _childId ? state : _withDevice(_load(childId));

  /// Remplace les réglages de [childId] (questionnaire de réglages) : ceux
  /// affichés si c'est l'enfant actif, sinon seulement ceux enregistrés.
  void replaceFor(String childId, SensorySettings value) {
    if (childId == _childId) return replaceAll(value);
    _prefs.setString(settingsKeyFor(childId), jsonEncode(value.toMap()));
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
