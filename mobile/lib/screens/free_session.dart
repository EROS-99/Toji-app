import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/active_session.dart';
import '../data/defaults.dart';
import '../data/equipment.dart';
import '../data/store.dart';
import '../logic/stats.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/glass.dart';

/// Séance hors programme : elle doit toucher les zones de la séance prévue ce jour-là.
/// Retourne true si une séance a été lancée.
Future<bool> openFreeSession(BuildContext context, {String? overrideDate, int? overrideDow}) async {
  final r = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => _FreeSessionPage(overrideDate: overrideDate, overrideDow: overrideDow)),
  );
  return r == true;
}

class _FreeSessionPage extends StatefulWidget {
  final String? overrideDate;
  final int? overrideDow;
  const _FreeSessionPage({this.overrideDate, this.overrideDow});
  @override
  State<_FreeSessionPage> createState() => _FreeSessionPageState();
}

class _FreeSessionPageState extends State<_FreeSessionPage> {
  final Set<String> sel = {};

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final mine = Equipment.of(store.settings);
    final fullCatalog = store.catalog;
    final catalog = fullCatalog.where(mine.canDo).toList();
    String? zoneOf(String n) => fullCatalog.where((x) => x.n == n).firstOrNull?.zone;

    final dow = widget.overrideDow ?? weekday0(DateTime.now());
    final day = store.dayProgram(dow);
    final planZones = day.rest ? <String>[] : day.ex.map((e) => zoneOf(e.n)).whereType<String>().toSet().toList();
    final covered = sel.map(zoneOf).whereType<String>().toSet();
    final allZones = [...zonesOrder, ...catalog.map((e) => e.zone).where((z) => z.isNotEmpty && !zonesOrder.contains(z)).toSet()];
    final when = widget.overrideDate != null ? 'Ce jour-là' : "Aujourd'hui";

    Widget chip(String label, bool on, {VoidCallback? onTap}) => FilterChip(
          label: Text(label, style: TextStyle(fontSize: 12, color: on ? const Color(0xFF0B0E17) : c.text)),
          selected: on,
          showCheckmark: false,
          selectedColor: c.accent1,
          backgroundColor: c.glass,
          side: BorderSide(color: c.glassBorder),
          onSelected: onTap == null ? null : (_) => onTap(),
        );

    return Container(
      color: c.bg1,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent, title: const Text(freeSessionName)),
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                planZones.isNotEmpty
                    ? '$when, la séance prévue est « ${day.name} ». Ta séance doit toucher ces zones :'
                    : '$when est un jour de repos : aucune zone n\'est imposée.',
                style: TextStyle(color: c.sub, fontSize: 13),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final z in planZones) chip('${covered.contains(z) ? '✓ ' : ''}$z', covered.contains(z)),
              ]),
              for (final z in allZones)
                Builder(builder: (_) {
                  final names = catalog.where((e) => e.zone == z).map((e) => e.n).toSet().toList();
                  if (names.isEmpty) return const SizedBox.shrink();
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SectionTitle(z),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final n in names) chip(n, sel.contains(n), onTap: () => setState(() => sel.contains(n) ? sel.remove(n) : sel.add(n))),
                    ]),
                  ]);
                }),
              const SizedBox(height: 16),
              PrimaryButton('Commencer la séance', onPressed: () {
                if (sel.isEmpty) return showToast(context, 'Choisis au moins un exercice.');
                final missing = planZones.where((z) => !covered.contains(z)).toList();
                if (missing.isNotEmpty) return showToast(context, 'Il manque : ${missing.join(', ')}');
                final ex = sel.map((n) {
                  final ce = catalog.firstWhere((x) => x.n == n);
                  return ce.toExercise()..timed = isTimedName(n) || ce.timed;
                }).toList();
                context.read<ActiveSession>().start(
                  DayTemplate(name: freeSessionName, ex: ex),
                  overrideDow: widget.overrideDate != null ? dow : null,
                  overrideDate: widget.overrideDate,
                );
                Navigator.pop(context, true);
              }),
              const SizedBox(height: 8),
              GhostButton('Annuler', onPressed: () => Navigator.pop(context, false)),
            ]),
          ),
        ]),
      ),
    );
  }
}
