import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/defaults.dart';
import '../data/store.dart';
import '../logic/stats.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/glass.dart';

/// Rapport hebdomadaire ou mensuel
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final month = store.pref('toji_rep_per') == 'month';
    final stat = store.pref('toji_rep_stat') ?? 'fam:gainage';
    final r = reportFor(store.sessions, store.program, month: month, stat: stat);

    Widget card(String v, String l, {VoidCallback? onTap}) => Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: Glass(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
              child: Column(children: [
                Text(v, style: Theme.of(context).textTheme.titleLarge!.copyWith(fontSize: 20)),
                Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.sub)),
                if (onTap != null) Icon(Icons.expand_more, size: 14, color: c.sub),
              ]),
            ),
          ),
        );

    return ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(month ? 'Rapport mensuel' : 'Rapport hebdomadaire', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: const [ButtonSegment(value: false, label: Text('Semaine')), ButtonSegment(value: true, label: Text('Mois'))],
              selected: {month},
              showSelectedIcon: false,
              onSelectionChanged: (s) => store.setPref('toji_rep_per', s.first ? 'month' : 'week'),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            card('${r.done}', 'séances faites'),
            const SizedBox(width: 8),
            card('${r.missed}', 'séances manquées'),
            const SizedBox(width: 8),
            card('${r.total}${goalIsTimed(stat) ? 's' : ''}', 'total ${goalLabel(stat).toLowerCase()}', onTap: () => _pickStat(context, store)),
          ]),
          const SectionTitle('Progression'),
          if (r.rows.isEmpty)
            Text('Pas encore assez de données.', style: TextStyle(color: c.sub, fontSize: 13))
          else ...[
            Text(
              month
                  ? 'Meilleure série du mois, comparée au mois précédent. « — » = pas de donnée le mois passé pour comparer.'
                  : "Meilleure série de la semaine, comparée à la semaine d'avant. « — » = pas de donnée la semaine passée pour comparer.",
              style: TextStyle(color: c.sub, fontSize: 12),
            ),
            Text(
              'Exercices avec charge : force estimée en kg (calculée à partir du poids et des reps).',
              style: TextStyle(color: c.sub, fontSize: 12),
            ),
            const SizedBox(height: 8),
            for (final row in r.rows)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.glassBorder))),
                child: Row(children: [
                  Expanded(child: Text(row.name, style: const TextStyle(fontSize: 13))),
                  Text('${row.cur ?? '-'}${row.kg && row.cur != null ? ' kg' : ''} ', style: const TextStyle(fontSize: 13)),
                  _diff(context, row),
                ]),
              ),
          ],
        ]),
      ),
    ]);
  }

  Widget _diff(BuildContext context, ProgressRow r) {
    if (r.cur == null || r.prev == null) return Text('—', style: TextStyle(color: context.toji.sub));
    final d = r.cur! - r.prev!;
    if (d > 0) return Text('▲ +$d', style: const TextStyle(color: TojiColors.ok, fontSize: 13));
    if (d < 0) return Text('▼ $d', style: const TextStyle(color: TojiColors.danger, fontSize: 13));
    return Text('= 0', style: TextStyle(color: context.toji.sub, fontSize: 13));
  }

  Future<void> _pickStat(BuildContext context, AppStore store) async {
    final key = await pickExerciseKey(context, store.catalog, title: "Choisir l'exercice");
    if (key != null) store.setPref('toji_rep_stat', key);
  }
}

/// Liste groupée (familles puis zones) pour choisir un exercice ou une famille
Future<String?> pickExerciseKey(BuildContext context, List<CatalogExercise> catalog, {required String title}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.toji.bg2,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (ctx, scroll) => ListView(controller: scroll, padding: const EdgeInsets.all(18), children: [
        Text(title, style: Theme.of(ctx).textTheme.titleLarge),
        for (final (label, items) in groupedChoices(catalog)) ...[
          SectionTitle(label),
          for (final k in items) ListTile(dense: true, title: Text(goalLabel(k)), onTap: () => Navigator.pop(ctx, k)),
        ],
      ]),
    ),
  );
}

class ProgressRow {
  final String name;
  final int? cur, prev;
  final bool kg; // force estimée en kg
  ProgressRow(this.name, this.cur, this.prev, {this.kg = false});
}

class Report {
  final int done, missed, total;
  final List<ProgressRow> rows;
  Report(this.done, this.missed, this.total, this.rows);
}

/// Calcul du rapport (même logique que renderReport sur le web)
Report reportFor(List<Session> sessions, Program prog, {required bool month, required String stat, DateTime? now}) {
  final today = dayOnly(now ?? DateTime.now());
  final DateTime start, prevStart;
  if (month) {
    start = DateTime(today.year, today.month, 1);
    prevStart = DateTime(today.year, today.month - 1, 1);
  } else {
    start = today.subtract(Duration(days: (today.weekday + 6) % 7));
    prevStart = DateTime(start.year, start.month, start.day - 7);
  }
  final inPeriod = sessions.where((s) => !s.date.isBefore(start)).toList();
  final done = inPeriod.where((s) => !s.skip).toList();
  final doneKeys = inPeriod.map((s) => localKey(s.date)).toSet();
  var missed = 0;
  for (var d = start; d.isBefore(today); d = DateTime(d.year, d.month, d.day + 1)) {
    if (prog.dayProgram(weekday0(d)).rest) continue;
    if (!doneKeys.contains(localKey(d))) missed++;
  }
  var total = 0;
  for (final s in done) {
    for (final e in s.entries.where((e) => goalMatches(stat, e.name))) {
      total += e.total;
    }
  }
  // Exercice avec charge : force estimée (kg) ; sinon meilleure série (reps ou secondes)
  final loadedNames = <String>{};
  Map<String, int> maxBy(Iterable<Session> list) {
    final m = <String, int>{};
    for (final s in list) {
      for (final e in s.entries) {
        int mx;
        if (e.hasWeights) {
          loadedNames.add(e.name);
          mx = e.bestE1rm.round();
          if (mx == 0) continue;
        } else {
          final vals = e.values.whereType<int>();
          if (vals.isEmpty) continue;
          mx = vals.reduce((a, b) => a > b ? a : b);
        }
        if (!m.containsKey(e.name) || mx > m[e.name]!) m[e.name] = mx;
      }
    }
    return m;
  }

  final cur = maxBy(done);
  final prev = maxBy(sessions.where((s) => !s.date.isBefore(prevStart) && s.date.isBefore(start)));
  final names = {...cur.keys, ...prev.keys};
  return Report(done.length, missed, total, [for (final n in names) ProgressRow(n, cur[n], prev[n], kg: loadedNames.contains(n))]);
}
