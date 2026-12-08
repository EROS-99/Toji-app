import '../data/defaults.dart';
import '../models.dart';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
String localKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';
int weekday0(DateTime d) => d.weekday % 7; // 0 = dimanche, comme en JS

Map<String, List<Session>> groupByDay(List<Session> sessions) {
  final m = <String, List<Session>>{};
  for (final s in sessions) {
    m.putIfAbsent(localKey(s.date), () => []).add(s);
  }
  return m;
}

DateTime weekStart() {
  final t = dayOnly(DateTime.now());
  return t.subtract(Duration(days: (t.weekday + 6) % 7));
}

class StreakInfo {
  final int streak;
  final DateTime? pendingDay;
  StreakInfo(this.streak, this.pendingDay);
}

/// Règles : repos et saut ne cassent pas la série ; une séance prévue non faite
/// reste « en attente » jusqu'à minuit le lendemain, puis casse la série.
StreakInfo computeStreak(List<Session> sessions, Program prog) {
  final byKey = groupByDay(sessions);
  final today = dayOnly(DateTime.now());
  var streak = 0;
  DateTime? pending;
  var d = today;
  for (var n = 0; n < 730; n++) {
    final list = byKey[localKey(d)] ?? [];
    final real = list.where((s) => !s.skip);
    if (real.isNotEmpty) {
      streak++;
    } else if (list.isNotEmpty || prog.dayProgram(weekday0(d)).rest || d == today) {
      // neutre
    } else {
      final diff = today.difference(d).inDays;
      if (diff == 1) {
        pending ??= d;
      } else {
        break;
      }
    }
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return StreakInfo(streak, pending);
}

enum DayStatus { done, free, skip, future, rest, today, pending, missed }

DayStatus dayStatus(DateTime d, Map<String, List<Session>> byKey, Program prog) {
  final today = dayOnly(DateTime.now());
  final list = byKey[localKey(d)] ?? [];
  final real = list.where((s) => !s.skip).toList();
  final diff = today.difference(dayOnly(d)).inDays;
  if (real.isNotEmpty) return real.every((s) => s.dayName == freeSessionName) ? DayStatus.free : DayStatus.done;
  if (list.isNotEmpty) return DayStatus.skip;
  if (diff < 0) return DayStatus.future;
  if (prog.dayProgram(weekday0(d)).rest) return DayStatus.rest;
  if (diff == 0) return DayStatus.today;
  if (diff == 1) return DayStatus.pending;
  return DayStatus.missed;
}

/// Résumé de fin de séance.
/// Exercices avec charge : on compare le volume (kg × reps) et la force estimée,
/// donc monter le poids en faisant moins de reps compte bien comme un progrès.
Map<String, dynamic> buildSummary(DayTemplate day, List<Entry> entries, List<Session> prev, int? minutes) {
  final done = prev.where((s) => !s.skip).toList();
  final sameDay = done.where((s) => s.dayName == day.name).toList();
  final last = sameDay.isEmpty ? null : sameDay.last;
  bool timedOf(String name) => day.ex.any((x) => x.n == name && x.timed);
  Iterable<Entry> pastOf(List<Session> list, String name) => list.expand((s) => s.entries.where((x) => x.name == name));
  final ratios = <double>[];
  var reps = 0, secs = 0, series = 0;
  var volume = 0.0;
  final records = <String>[];
  for (final en in entries) {
    final vals = en.values.whereType<int>().toList();
    series += vals.length;
    final total = en.total;
    final timed = timedOf(en.name);
    timed ? secs += total : reps += total;
    if (vals.isEmpty) {
      ratios.add(0);
      continue;
    }
    if (en.hasWeights) {
      volume += en.volume;
      // Réussite comparée au meilleur volume sur cette même séance
      final bestVol = pastOf(sameDay, en.name).fold(0.0, (a, e) => e.volume > a ? e.volume : a);
      ratios.add(bestVol > 0 ? (en.volume / bestVol).clamp(0, 1).toDouble() : 1);
      // Record : meilleure force estimée jamais atteinte sur cet exercice
      final bestE = pastOf(done, en.name).fold(0.0, (a, e) => e.bestE1rm > a ? e.bestE1rm : a);
      if (bestE > 0 && en.bestE1rm > bestE) records.add('${en.name} · ${en.bestSetLabel} (force estimée ${en.bestE1rm.round()} kg)');
      continue;
    }
    var bestSame = 0;
    for (final e in pastOf(sameDay, en.name)) {
      if (e.total > bestSame) bestSame = e.total;
    }
    ratios.add(bestSame > 0 ? (total / bestSame).clamp(0, 1).toDouble() : 1);
    var bestAll = 0;
    for (final e in pastOf(done, en.name)) {
      if (e.total > bestAll) bestAll = e.total;
    }
    if (bestAll > 0 && total > bestAll) records.add('${en.name} · $total${timed ? ' s' : ' reps'}');
  }
  final ring = ratios.isEmpty ? 0 : (ratios.reduce((a, b) => a + b) / ratios.length * 100).round();
  String compare;
  if (last == null) {
    compare = 'Première séance de ce jour : pas encore de comparaison';
  } else {
    final lr = last.entries.where((e) => !timedOf(e.name)).fold(0, (a, e) => a + e.total);
    final ls = last.entries.where((e) => timedOf(e.name)).fold(0, (a, e) => a + e.total);
    final lv = last.entries.fold(0.0, (a, e) => a + e.volume);
    final dr = reps - lr, ds = secs - ls, dv = (volume - lv).round();
    compare = '${dr >= 0 ? '+' : ''}$dr reps · ${ds >= 0 ? '+' : ''}$ds s';
    if (volume > 0 || lv > 0) compare += ' · ${dv >= 0 ? '+' : ''}$dv kg soulevés';
    compare += ' vs dernière séance';
  }
  return {
    'title': day.name,
    'ring': ring,
    'reps': reps,
    'secs': secs,
    'kg': volume.round(),
    'series': series,
    'minutes': minutes,
    'compare': compare,
    'records': records,
    'entries': entries.map((e) => e.toJson()).toList(),
  };
}

/// Progression d'un objectif du mois
int goalProgress(GoalSlot slot, List<Session> sessions) {
  final mk = monthKey(DateTime.now());
  var total = 0;
  for (final s in sessions.where((x) => !x.skip && monthKey(x.date) == mk)) {
    for (final e in s.entries.where((e) => goalMatches(slot.ex, e.name))) {
      total += e.total;
    }
  }
  return total;
}

String fmtSecs(int n) => n >= 60 ? '${n ~/ 60} min ${n % 60} s' : '$n s';

/// Rattrapage par texte : une ligne par exercice, « Pompes: 15,12,10 »
List<Entry> parseImportText(String text) {
  final out = <Entry>[];
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    final idx = line.indexOf(':');
    if (idx <= 0) continue;
    final name = line.substring(0, idx).trim();
    final values = line.substring(idx + 1).split(RegExp(r'[,;\s]+')).map(int.tryParse).whereType<int>().toList();
    if (name.isNotEmpty && values.isNotEmpty) out.add(Entry(name: name, values: values));
  }
  return out;
}
