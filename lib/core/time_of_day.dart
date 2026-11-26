/// Outils d'heure partagés : thème clair / sombre automatique et choix du
/// moment de la routine. Les heures sont en minutes depuis minuit
/// (7 h 30 = 450).
library;

/// Minutes écoulées depuis minuit pour [time].
int minutesOf(DateTime time) => time.hour * 60 + time.minute;

/// `true` si [time] est dans l'intervalle [start, end[ (en minutes depuis
/// minuit). Gère le passage de minuit : de 19:00 à 7:00, par exemple.
bool isBetween(DateTime time, int start, int end) {
  final m = minutesOf(time);
  if (start == end) return false;
  return start < end ? (m >= start && m < end) : (m >= start || m < end);
}

/// « 07:00 » pour 420.
String formatMinutes(int minutes) {
  final h = (minutes ~/ 60) % 24;
  final m = minutes % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

/// Moment de la journée, avec les valeurs de `Routine.moment` : `'matin'`
/// avant midi, `'apres-midi'` jusqu'à 18 h, puis `'soir'`. Utilisé pour
/// choisir la routine (« Ma journée », tableau de bord) et la salutation.
String momentOfDay(DateTime time) {
  if (time.hour < 12) return 'matin';
  if (time.hour < 18) return 'apres-midi';
  return 'soir';
}
