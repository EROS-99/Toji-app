import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../logic/stats.dart';
import '../theme.dart';

/// Calendrier de série : un mois, chaque jour coloré selon son statut
void showStreakCalendar(BuildContext context) {
  showDialog(context: context, builder: (_) => const _CalendarDialog());
}

class _CalendarDialog extends StatefulWidget {
  const _CalendarDialog();
  @override
  State<_CalendarDialog> createState() => _CalendarDialogState();
}

class _CalendarDialogState extends State<_CalendarDialog> {
  late DateTime cur = DateTime(DateTime.now().year, DateTime.now().month, 1);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final today = dayOnly(DateTime.now());
    var earliest = today;
    for (final s in store.sessions) {
      if (dayOnly(s.date).isBefore(earliest)) earliest = dayOnly(s.date);
    }
    final minM = DateTime(earliest.year, earliest.month, 1);
    final canPrev = cur.isAfter(minM);
    final canNext = !(cur.year == today.year && cur.month == today.month);
    final byKey = groupByDay(store.sessions);
    final offset = (cur.weekday + 6) % 7;
    final days = DateTime(cur.year, cur.month + 1, 0).day;
    final counts = {DayStatus.done: 0, DayStatus.rest: 0, DayStatus.missed: 0, DayStatus.skip: 0};
    final cells = <Widget>[
      for (final l in ['L', 'M', 'M', 'J', 'V', 'S', 'D']) Center(child: Text(l, style: TextStyle(fontSize: 11, color: c.sub))),
      for (var i = 0; i < offset; i++) const SizedBox.shrink(),
    ];
    for (var n = 1; n <= days; n++) {
      final d = DateTime(cur.year, cur.month, n);
      final st = dayStatus(d, byKey, store.program);
      if (counts.containsKey(st)) counts[st] = counts[st]! + 1;
      cells.add(_cell(context, n, st, d == today));
    }
    final title = DateFormat.yMMMM('fr_FR').format(cur);

    Widget legend(Color? fill, String label, {Color? border}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: fill, shape: BoxShape.circle, border: border == null ? null : Border.all(color: border)),
          ),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 11, color: c.sub)),
        ]);

    return AlertDialog(
      contentPadding: const EdgeInsets.all(18),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            IconButton(onPressed: canPrev ? () => setState(() => cur = DateTime(cur.year, cur.month - 1, 1)) : null, icon: const Icon(Icons.chevron_left)),
            Expanded(child: Text(title[0].toUpperCase() + title.substring(1), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
            IconButton(onPressed: canNext ? () => setState(() => cur = DateTime(cur.year, cur.month + 1, 1)) : null, icon: const Icon(Icons.chevron_right)),
          ]),
          const SizedBox(height: 8),
          GridView.count(crossAxisCount: 7, shrinkWrap: true, mainAxisSpacing: 6, crossAxisSpacing: 6, physics: const NeverScrollableScrollPhysics(), children: cells),
          const SizedBox(height: 12),
          Wrap(spacing: 10, runSpacing: 6, children: [
            legend(const Color(0xFF9EF0B8), 'faite'),
            legend(const Color(0xFF8B6CF6), 'hors programme'),
            legend(c.glass, 'repos', border: c.glassBorder),
            legend(const Color(0xFFFF6B6B), 'ratée'),
            legend(null, 'sautée', border: c.sub),
            legend(null, 'en attente', border: c.accent1),
          ]),
          const SizedBox(height: 10),
          Text(
            '${counts[DayStatus.done]} faites · ${counts[DayStatus.rest]} repos · ${counts[DayStatus.missed]} ratées · ${counts[DayStatus.skip]} sautées',
            style: TextStyle(fontSize: 12, color: c.sub),
          ),
        ]),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
    );
  }

  Widget _cell(BuildContext context, int n, DayStatus st, bool isToday) {
    final c = context.toji;
    final (Color? bg, Color fg, Color? border) = switch (st) {
      DayStatus.done => (const Color(0xFF9EF0B8), const Color(0xFF0B0E17), null),
      DayStatus.free => (const Color(0xFF8B6CF6), Colors.white, null),
      DayStatus.missed => (const Color(0xFFFF6B6B), Colors.white, null),
      DayStatus.rest => (c.glass, c.sub, null),
      DayStatus.skip => (null, c.sub, c.sub),
      DayStatus.pending => (null, c.accent1, c.accent1),
      DayStatus.today => (null, c.accent1, c.accent1),
      DayStatus.future => (null, c.sub.withValues(alpha: 0.6), null),
    };
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: border == null && !isToday ? null : Border.all(color: border ?? c.text, width: isToday ? 2 : 1),
      ),
      child: Text('$n', style: TextStyle(fontSize: 12, color: fg, fontWeight: FontWeight.w600)),
    );
  }
}
