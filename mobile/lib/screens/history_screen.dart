import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../data/defaults.dart';
import '../logic/stats.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/summary_sheet.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final list = store.sessions.reversed.toList();
    final fmt = DateFormat('EEEE d MMMM', 'fr_FR');
    return ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Historique', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (list.isEmpty) Text("Aucune séance enregistrée pour l'instant.", style: TextStyle(color: c.sub, fontSize: 13)),
          for (final s in list)
            InkWell(
              onTap: s.skip ? null : () => _open(context, store, s),
              onLongPress: () => _delete(context, store, s),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.glassBorder))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.dayName ?? 'Séance', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text('${fmt.format(s.date)} — ${s.skip ? 'Jour sauté (voyage)' : '${s.entries.length} exercices'}', style: TextStyle(fontSize: 12, color: c.sub)),
                ]),
              ),
            ),
          if (list.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Touche une séance pour voir son résumé, appui long pour la supprimer.', style: TextStyle(fontSize: 11, color: c.sub)),
          ],
        ]),
      ),
    ]);
  }

  void _open(BuildContext context, AppStore store, Session s) {
    final tpl = store.program.templates.values.where((t) => t.name == s.dayName).firstOrNull;
    final day = DayTemplate(
      name: s.dayName ?? 'Séance',
      ex: tpl != null && tpl.ex.isNotEmpty ? tpl.ex : s.entries.map((e) => Exercise(n: e.name, timed: isTimedName(e.name))).toList(),
    );
    final d = s.summary ?? buildSummary(day, s.entries, store.sessions.where((x) => !x.skip && x.date.isBefore(s.date)).toList(), null);
    showSummary(context, d, label: DateFormat('d MMMM yyyy', 'fr_FR').format(s.date), onDelete: () => _delete(context, store, s));
  }

  Future<void> _delete(BuildContext context, AppStore store, Session s) async {
    if (await confirmDialog(context, 'Supprimer cette séance ? Elle sera aussi retirée de ton compte.', yes: 'Supprimer')) {
      await store.deleteSession(s);
    }
  }
}

