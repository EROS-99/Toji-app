import '../models.dart';

const dayNames = ['Dimanche', 'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];
const zonesOrder = ['Pectoraux', 'Dos', 'Épaules', 'Bras', 'Jambes', 'Abdos'];
const freeSessionName = 'Séance hors programme';

Program defaultProgram() {
  Exercise e(String n, String r, int s, {bool timed = false, int dur = 30}) => Exercise(n: n, range: r, sets: s, timed: timed, dur: dur);
  return Program(templates: {
    't_pec': DayTemplate(name: 'Pectoraux + Triceps + Abdos', ex: [
      e('Pompes classiques', '10–20', 4),
      e('Pompes pieds surélevés', '8–15', 4),
      e('Pompes diamant', '8–15', 3),
      e('Pompes lentes', '8–12', 3),
      e('Crunchs', '15–25', 3),
      e('Gainage', '30–60 sec', 3, timed: true),
    ]),
    't_jambes': DayTemplate(name: 'Jambes', ex: [
      e('Squats', '12–20', 4),
      e('Fentes avant', '10–15/jambe', 3),
      e('Squats bulgares', '8–12/jambe', 3),
      e('Squats pause en bas', '10–15', 3),
      e('Mollets debout', '15–25', 4),
      e('Gainage', '30–60 sec', 3, timed: true),
    ]),
    't_epaules': DayTemplate(name: 'Épaules + Dos + Abdos', ex: [
      e('Pike push-ups', '8–15', 4),
      e('Élévations latérales improvisées', '12–20', 3),
      e('Reverse snow angels', '12–20', 3),
      e('Superman', '12–20', 3),
      e('Rowing sac à dos', '10–15', 4),
      e('Crunchs', '15–25', 3),
      e('Gainage latéral', '30–45 sec/côté', 3, timed: true),
    ]),
    't_full': DayTemplate(name: 'Full Body', ex: [
      e('Pompes pieds surélevés', '8–15', 3),
      e('Pompes diamant', '8–15', 3),
      e('Squats', '15–20', 3),
      e('Fentes', '10–15/jambe', 3),
      e('Pike push-ups', '8–15', 3),
      e('Rowing sac à dos', '10–15', 3),
      e('Crunchs', '15–25', 3),
    ]),
    't_repos': DayTemplate(name: 'Repos', rest: true),
  }, dayMap: {0: 't_repos', 1: 't_pec', 2: 't_jambes', 3: 't_repos', 4: 't_epaules', 5: 't_repos', 6: 't_full'});
}

bool isTimedName(String n) {
  final l = n.toLowerCase();
  return l.contains('gainage') || l.contains('planche');
}

/// Familles d'exercices pour les objectifs du mois
class Family {
  final String label;
  final RegExp re;
  final bool timed;
  const Family(this.label, this.re, this.timed);
}

final families = <String, Family>{
  'pompes': Family('Pompes (toutes)', RegExp('pompe|push', caseSensitive: false), false),
  'squats': Family('Squats et fentes (tous)', RegExp('squat|fente', caseSensitive: false), false),
  'gainage': Family('Gainage (tous)', RegExp('gainage|planche', caseSensitive: false), true),
};

String goalLabel(String key) => key.startsWith('fam:') ? (families[key.substring(4)]?.label ?? key) : key;
bool goalMatches(String key, String name) {
  if (key.startsWith('fam:')) return families[key.substring(4)]?.re.hasMatch(name) ?? false;
  return key == name;
}

bool goalIsTimed(String key) => key.startsWith('fam:') ? (families[key.substring(4)]?.timed ?? false) : isTimedName(key);

const slotColors = ['#34D27B', '#F5A524', '#7C8CF9'];

/// Choix proposés pour un objectif ou une stat : familles, puis exercices par zone
List<(String, List<String>)> groupedChoices(List<CatalogExercise> catalog) {
  final groups = <(String, List<String>)>[('Groupes', families.keys.map((k) => 'fam:$k').toList())];
  final zones = [...zonesOrder];
  for (final e in catalog) {
    if (e.zone.isNotEmpty && !zones.contains(e.zone)) zones.add(e.zone);
  }
  for (final z in zones) {
    final items = catalog.where((e) => e.zone == z).map((e) => e.n).toSet().toList();
    if (items.isNotEmpty) groups.add((z, items));
  }
  final rest = catalog.where((e) => e.zone.isEmpty).map((e) => e.n).toSet().toList();
  if (rest.isNotEmpty) groups.add(('Autres', rest));
  return groups;
}
