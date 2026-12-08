// Modèles de données. Les formats JSON sont identiques à ceux de la version web
// (localStorage et Supabase), pour que les deux versions partagent les mêmes données.

class Exercise {
  String n; // nom
  String range;
  int sets;
  bool timed;
  int dur;
  String? note;
  bool weighted; // se fait avec une charge : on note les kg

  Exercise({required this.n, this.range = '', this.sets = 3, this.timed = false, this.dur = 30, this.note, this.weighted = false});

  factory Exercise.fromJson(Map<String, dynamic> j) => Exercise(
        n: j['n'] as String? ?? '',
        range: j['range'] as String? ?? '',
        sets: (j['sets'] as num?)?.toInt() ?? 3,
        timed: j['timed'] == true,
        dur: (j['dur'] as num?)?.toInt() ?? 30,
        note: j['note'] as String?,
        weighted: j['kg'] == true,
      );

  Map<String, dynamic> toJson() => {
        'n': n,
        'range': range,
        'sets': sets,
        if (timed) 'timed': true,
        if (timed) 'dur': dur,
        if (note != null && note!.isNotEmpty) 'note': note,
        if (weighted) 'kg': true,
      };
}

class DayTemplate {
  String name;
  bool rest;
  List<Exercise> ex;

  DayTemplate({required this.name, this.rest = false, List<Exercise>? ex}) : ex = ex ?? [];

  factory DayTemplate.fromJson(Map<String, dynamic> j) => DayTemplate(
        name: j['name'] as String? ?? '',
        rest: j['rest'] == true,
        ex: ((j['ex'] as List?) ?? []).map((e) => Exercise.fromJson(Map<String, dynamic>.from(e))).toList(),
      );

  Map<String, dynamic> toJson() => rest ? {'name': name, 'rest': true} : {'name': name, 'ex': ex.map((e) => e.toJson()).toList()};
}

class Program {
  Map<String, DayTemplate> templates;
  Map<int, String> dayMap; // 0 = dimanche … 6 = samedi

  Program({required this.templates, required this.dayMap});

  DayTemplate dayProgram(int weekday0) => templates[dayMap[weekday0]] ?? DayTemplate(name: 'Repos', rest: true);

  factory Program.fromJson(Map<String, dynamic> j) => Program(
        templates: (j['templates'] as Map).map((k, v) => MapEntry(k as String, DayTemplate.fromJson(Map<String, dynamic>.from(v)))),
        dayMap: (j['dayMap'] as Map).map((k, v) => MapEntry(int.parse(k.toString()), v as String)),
      );

  Map<String, dynamic> toJson() => {
        'templates': templates.map((k, v) => MapEntry(k, v.toJson())),
        'dayMap': dayMap.map((k, v) => MapEntry(k.toString(), v)),
      };
}

class Entry {
  String name;
  List<int?> values; // reps (ou secondes) par série
  List<double?> weights; // kg par série (vide si sans charge) — ignoré par la version web
  Entry({required this.name, required this.values, List<double?>? weights}) : weights = weights ?? [];

  int get total => values.fold(0, (a, v) => a + (v ?? 0));
  bool get hasWeights => weights.any((w) => w != null && w > 0);

  double? weightAt(int i) => i < weights.length ? weights[i] : null;

  /// Volume soulevé : somme des kg × reps
  double get volume {
    var v = 0.0;
    for (var i = 0; i < values.length; i++) {
      final w = weightAt(i), r = values[i];
      if (w != null && r != null) v += w * r;
    }
    return v;
  }

  /// Meilleure force estimée (1RM, formule d'Epley) sur les séries de l'exercice
  double get bestE1rm {
    var best = 0.0;
    for (var i = 0; i < values.length; i++) {
      final w = weightAt(i), r = values[i];
      if (w != null && w > 0 && r != null && r > 0) {
        final e = r == 1 ? w : w * (1 + r / 30);
        if (e > best) best = e;
      }
    }
    return best;
  }

  /// Meilleure série « kg × reps » (celle qui donne la meilleure force estimée)
  String get bestSetLabel {
    var best = 0.0;
    var label = '';
    for (var i = 0; i < values.length; i++) {
      final w = weightAt(i), r = values[i];
      if (w != null && w > 0 && r != null && r > 0) {
        final e = r == 1 ? w : w * (1 + r / 30);
        if (e > best) {
          best = e;
          label = '${fmtKg(w)} kg × $r';
        }
      }
    }
    return label;
  }

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        name: j['name'] as String? ?? '',
        values: ((j['values'] as List?) ?? []).map((v) => (v as num?)?.toInt()).toList(),
        weights: ((j['weights'] as List?) ?? []).map((v) => (v as num?)?.toDouble()).toList(),
      );
  Map<String, dynamic> toJson() => {'name': name, 'values': values, if (hasWeights) 'weights': weights};
}

String fmtKg(double kg) => kg == kg.roundToDouble() ? kg.toInt().toString() : kg.toStringAsFixed(1);

class Session {
  String id;
  DateTime date;
  int day;
  String? dayName;
  List<Entry> entries;
  bool skip;
  Map<String, dynamic>? summary;

  Session({required this.id, required this.date, required this.day, this.dayName, List<Entry>? entries, this.skip = false, this.summary})
      : entries = entries ?? [];

  // Format localStorage (web)
  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'] as String? ?? '',
        date: DateTime.parse(j['date'] as String).toLocal(),
        day: (j['day'] as num?)?.toInt() ?? 0,
        dayName: (j['dayName'] ?? j['day_name']) as String?,
        entries: ((j['entries'] as List?) ?? []).map((e) => Entry.fromJson(Map<String, dynamic>.from(e))).toList(),
        skip: j['skip'] == true,
        summary: j['summary'] == null ? null : Map<String, dynamic>.from(j['summary']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toUtc().toIso8601String(),
        'day': day,
        'dayName': dayName,
        'entries': entries.map((e) => e.toJson()).toList(),
        if (skip) 'skip': true,
        if (summary != null) 'summary': summary,
      };

  // Format de la table Supabase « sessions »
  Map<String, dynamic> toRow() => {
        'id': id,
        'date': date.toUtc().toIso8601String(),
        'day': day,
        'day_name': dayName,
        'entries': entries.map((e) => e.toJson()).toList(),
        'skip': skip,
        'summary': summary,
      };
}

class CatalogExercise {
  final String n, zone, equip, range;
  final int sets;
  final bool timed, custom;
  final int dur;
  const CatalogExercise(this.n, this.zone, this.equip, this.sets, this.range, {this.timed = false, this.dur = 30, this.custom = false});

  factory CatalogExercise.fromJson(Map<String, dynamic> j) => CatalogExercise(
        j['n'] ?? '', j['zone'] ?? '', j['equip'] ?? '', (j['sets'] as num?)?.toInt() ?? 3, j['range'] ?? '',
        timed: j['timed'] == true, dur: (j['dur'] as num?)?.toInt() ?? 30, custom: true);

  Map<String, dynamic> toJson() =>
      {'n': n, 'zone': zone, 'equip': equip, 'sets': sets, 'range': range, 'custom': true, if (timed) 'timed': true, if (timed) 'dur': dur};

  Exercise toExercise() => Exercise(n: n, range: range, sets: sets, timed: timed, dur: dur, weighted: const {'Haltères', 'Barre', 'Machine', 'Sac à dos'}.contains(equip));
}

class GoalSlot {
  String ex; // nom d'exercice ou "fam:pompes"
  int target;
  String month; // "2026-12"
  String? color; // "#34D27B"
  GoalSlot({required this.ex, required this.target, required this.month, this.color});
  factory GoalSlot.fromJson(Map<String, dynamic> j) =>
      GoalSlot(ex: j['ex'] ?? '', target: (j['target'] as num?)?.toInt() ?? 0, month: j['month'] ?? '', color: j['color'] as String?);
  Map<String, dynamic> toJson() => {'ex': ex, 'target': target, 'month': month, if (color != null) 'color': color};
}

class AppSettings {
  Map<String, dynamic> raw; // on garde tout le JSON pour ne rien perdre lors de la synchro avec le web

  AppSettings(this.raw);

  factory AppSettings.defaults() => AppSettings({
        'theme': 'dark',
        'palette': 'principale',
        'appName': 'TOJI',
        'notifOn': false,
        'notifTimes': {'1': '19:00', '2': '19:00', '4': '19:00', '6': '10:00'},
        'notifEnabled': {'1': true, '2': true, '4': true, '6': true},
        'restSeconds': 60,
      });

  bool get light => raw['theme'] == 'light';
  set light(bool v) => raw['theme'] = v ? 'light' : 'dark';
  String get palette => raw['palette'] as String? ?? 'principale';
  set palette(String v) => raw['palette'] = v;
  String get appName => (raw['appName'] as String?)?.trim().isNotEmpty == true ? raw['appName'] : 'TOJI';
  set appName(String v) => raw['appName'] = v;
  int get restSeconds => (raw['restSeconds'] as num?)?.toInt() ?? 60;
  set restSeconds(int v) => raw['restSeconds'] = v;
  int get homeGoal => (raw['homeGoal'] as num?)?.toInt() ?? 0;
  set homeGoal(int v) => raw['homeGoal'] = v;

  List<GoalSlot?> get goalSlots {
    final list = (raw['goalSlots'] as List?) ?? [];
    return List.generate(3, (i) {
      final v = i < list.length ? list[i] : null;
      if (v != null) return GoalSlot.fromJson(Map<String, dynamic>.from(v));
      if (i == 0 && raw['monthGoal'] != null) return GoalSlot.fromJson(Map<String, dynamic>.from(raw['monthGoal']));
      return null;
    });
  }

  set goalSlots(List<GoalSlot?> slots) => raw['goalSlots'] = slots.map((s) => s?.toJson()).toList();
}
