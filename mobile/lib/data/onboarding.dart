import '../models.dart';
import 'catalog.dart';
import 'defaults.dart';
import 'equipment.dart';

const onbGoals = {'full': 'Tout le corps', 'haut': 'Haut du corps', 'bas': 'Jambes et fessiers'};
const onbLevels = {'debutant': 'Débutant', 'inter': 'Intermédiaire', 'avance': 'Avancé'};
const _levelSettings = {
  'debutant': (3, '8–12'),
  'inter': (4, '10–15'),
  'avance': (4, '12–20'),
};
const onbSuggest = {
  'full': ['Pompes classiques', 'Squats', 'Fentes avant', 'Gainage', 'Crunchs'],
  'haut': ['Pompes classiques', 'Pompes diamant', 'Pompes pieds surélevés', 'Gainage', 'Crunchs'],
  'bas': ['Squats', 'Fentes avant', 'Squats bulgares', 'Mollets debout'],
};

Exercise _onbExercise(String name, String level) {
  if (isTimedName(name)) return Exercise(n: name, range: '30–60 sec', sets: 3, timed: true, dur: 30);
  final lv = _levelSettings[level] ?? _levelSettings['debutant']!;
  final c = baseCatalog.where((e) => e.n == name).firstOrNull;
  // Avec charge : moins de reps, on progresse en poids
  if (c != null && loadedEquip.contains(c.equip)) return Exercise(n: name, range: level == 'debutant' ? '10–12' : '6–10', sets: lv.$1, weighted: true);
  return Exercise(n: name, range: lv.$2, sets: lv.$1);
}

/// Les exercices choisis sont répartis en séance A et B, en alternance,
/// et les jours d'entraînement alternent A / B (même règle que la version web).
Program buildOnboardingProgram(String goal, String level, List<int> days, List<String> names) {
  final list = names.isNotEmpty ? names : (onbSuggest[goal] ?? onbSuggest['full']!);
  final a = [for (var i = 0; i < list.length; i += 2) list[i]];
  final b = [for (var i = 1; i < list.length; i += 2) list[i]];
  final label = onbGoals[goal] ?? onbGoals['full']!;
  final templates = {
    't_onb_A': DayTemplate(name: '$label · A', ex: (a.isNotEmpty ? a : list).map((n) => _onbExercise(n, level)).toList()),
    't_onb_B': DayTemplate(name: '$label · B', ex: (b.isNotEmpty ? b : list).map((n) => _onbExercise(n, level)).toList()),
    't_onb_repos': DayTemplate(name: 'Repos', rest: true),
  };
  final dayMap = {for (var d = 0; d < 7; d++) d: 't_onb_repos'};
  var i = 0;
  for (final d in const [1, 2, 3, 4, 5, 6, 0]) {
    if (days.contains(d)) dayMap[d] = (i++ % 2 == 0) ? 't_onb_A' : 't_onb_B';
  }
  return Program(templates: templates, dayMap: dayMap);
}

/// Suggestions selon l'objectif ET le matériel
List<String> suggestFor(String goal, String place, Set<String> items) {
  final salle = place == 'salle';
  bool has(String k) => salle || items.contains(k);
  final base = [...?onbSuggest[goal]];
  final extra = <String>[];
  if (goal != 'bas') {
    if (has('halteres')) extra.addAll(['Développé haltères', 'Rowing haltère']);
    if (has('barre')) extra.add('Développé couché');
    if (has('traction')) extra.add('Tractions');
    if (salle) extra.addAll(['Tirage vertical', 'Développé épaules machine']);
  }
  if (goal != 'haut') {
    if (has('barre')) extra.add('Squat barre');
    if (has('halteres')) extra.add('Goblet squat');
    if (salle) extra.addAll(['Presse à cuisses', 'Leg curl']);
  }
  return [...base, ...extra.where((e) => !base.contains(e))];
}
