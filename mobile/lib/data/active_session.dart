import 'package:flutter/foundation.dart';

import '../logic/stats.dart';
import '../models.dart';
import 'equipment.dart';
import 'store.dart';

/// Séance en cours : chaque chiffre saisi est gardé sur le téléphone,
/// si l'app est fermée en pleine séance rien n'est perdu.
class ActiveSession extends ChangeNotifier {
  final AppStore store;
  ActiveSession(this.store) {
    _restore();
  }

  DayTemplate? day;
  int? dow; // jour de semaine forcé (rattrapage)
  String? dateOverride; // "2026-12-05" pour un rattrapage
  String pill = '';
  int? startedAt;
  final Map<String, String> values = {}; // "ex-serie" -> valeur saisie
  final Map<String, String> weights = {}; // "ex-serie" -> kg saisis
  final Set<String> done = {};

  bool get active => day != null;

  void start(DayTemplate d, {int? overrideDow, String? overrideDate, String? label}) {
    day = d;
    dow = overrideDow;
    dateOverride = overrideDate;
    final w = overrideDow ?? weekday0(DateTime.now());
    const names = ['Dimanche', 'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];
    pill = label ?? (overrideDate != null ? 'Rattrapage — ${names[w]}' : names[w]);
    startedAt = DateTime.now().millisecondsSinceEpoch;
    values.clear();
    weights.clear();
    done.clear();
    _persist();
    notifyListeners();
  }

  void setValue(int ex, int set, String v) {
    final k = '$ex-$set';
    v.isEmpty ? values.remove(k) : values[k] = v;
    _persist();
  }

  void setWeight(int ex, int set, String v) {
    final k = '$ex-$set';
    v.isEmpty ? weights.remove(k) : weights[k] = v.replaceAll(',', '.');
    _persist();
  }

  bool loaded(int ex) => day != null && isLoaded(day!.ex[ex], store.catalog);

  /// Poids proposé pour une série : celui de la dernière fois sur cet exercice
  String suggestedWeight(int ex, int set) {
    final name = day!.ex[ex].n;
    for (final s in store.sessions.reversed) {
      for (final e in s.entries.where((e) => e.name == name && e.hasWeights)) {
        final w = e.weightAt(set) ?? e.weights.lastWhere((x) => x != null, orElse: () => null);
        if (w != null) return fmtKg(w);
      }
    }
    return '';
  }

  void markDone(int ex, int set) {
    done.add('$ex-$set');
    _persist();
    notifyListeners();
  }

  bool isLastSet(int i, int s) => day != null && i == day!.ex.length - 1 && s == day!.ex[i].sets - 1;

  /// Enregistre la séance. Retourne le résumé, ou null si elle était déjà enregistrée.
  Future<Map<String, dynamic>?> finish() async {
    final d = day;
    if (d == null) return null;
    final entries = [
      for (var i = 0; i < d.ex.length; i++)
        Entry(
          name: d.ex[i].n,
          values: [for (var s = 0; s < d.ex[i].sets; s++) int.tryParse(values['$i-$s'] ?? '')],
          weights: loaded(i) ? [for (var s = 0; s < d.ex[i].sets; s++) double.tryParse(weights['$i-$s'] ?? '')] : null,
        ),
    ];
    final date = dateOverride != null ? DateTime.parse('${dateOverride!}T12:00:00') : DateTime.now();
    final dup = store.sessions.any((s) =>
        localKey(s.date) == localKey(date) &&
        s.dayName == d.name &&
        s.entries.length == entries.length &&
        List.generate(entries.length, (i) => listEquals(s.entries[i].values, entries[i].values) && s.entries[i].name == entries[i].name).every((x) => x));
    final minutes = startedAt == null ? null : ((DateTime.now().millisecondsSinceEpoch - startedAt!) / 60000).round().clamp(1, 100000);
    final wd = dow ?? weekday0(DateTime.now());
    _reset();
    if (dup) return null;
    final summary = buildSummary(d, entries, store.sessions, minutes);
    await store.addSession(Session(id: '', date: date, day: wd, dayName: d.name, entries: entries, summary: summary));
    return summary;
  }

  void cancel() => _reset();

  void _reset() {
    day = null;
    dow = null;
    dateOverride = null;
    startedAt = null;
    values.clear();
    weights.clear();
    done.clear();
    store.clearActive();
    notifyListeners();
  }

  void _persist() {
    if (day == null) return;
    store.saveActive({
      'dow': dow,
      'date': dateOverride,
      'day': day!.toJson(),
      'pill': pill,
      'values': values,
      'weights': weights,
      'done': done.toList(),
      'startedAt': startedAt,
    });
  }

  void _restore() {
    final s = store.loadActive();
    if (s == null || s['day'] == null) return;
    day = DayTemplate.fromJson(Map<String, dynamic>.from(s['day']));
    dow = s['dow'] as int?;
    dateOverride = s['date'] as String?;
    pill = s['pill'] as String? ?? '';
    startedAt = s['startedAt'] as int?;
    values.addAll(Map<String, String>.from(s['values'] ?? {}));
    weights.addAll(Map<String, String>.from(s['weights'] ?? {}));
    done.addAll(List<String>.from(s['done'] ?? []));
  }
}
