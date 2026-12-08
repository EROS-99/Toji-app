import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../widgets/calendar_dialog.dart';
import 'goals_screen.dart';
import 'history_screen.dart';
import 'report_screen.dart';

/// Onglet Suivi : Rapport / Historique / Objectifs (le dernier ouvert est retenu, comme sur le web)
class SuiviTab extends StatelessWidget {
  const SuiviTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    const subs = ['report', 'history', 'goals'];
    final cur = subs.indexOf(store.pref('toji_suivi_sub') ?? 'report').clamp(0, 2);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
        child: Row(children: [
          Expanded(
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Rapport')),
                ButtonSegment(value: 1, label: Text('Historique')),
                ButtonSegment(value: 2, label: Text('Objectifs')),
              ],
              selected: {cur},
              showSelectedIcon: false,
              onSelectionChanged: (s) => store.setPref('toji_suivi_sub', subs[s.first]),
            ),
          ),
          IconButton(tooltip: 'Calendrier de série', icon: const Icon(Icons.calendar_month), onPressed: () => showStreakCalendar(context)),
        ]),
      ),
      Expanded(child: IndexedStack(index: cur, children: const [ReportScreen(), HistoryScreen(), GoalsScreen()])),
    ]);
  }
}
