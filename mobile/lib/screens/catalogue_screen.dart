import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/active_session.dart';
import '../data/defaults.dart';
import '../data/equipment.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/glass.dart';

/// Catalogue : compose ta séance (6 exercices, 3 zones, 2 exercices par zone)
/// et ajoute tes propres exercices.
class CatalogueScreen extends StatefulWidget {
  final VoidCallback onLaunched;
  const CatalogueScreen({super.key, required this.onLaunched});
  @override
  State<CatalogueScreen> createState() => _CatalogueScreenState();
}

class _CatalogueScreenState extends State<CatalogueScreen> {
  final List<CatalogExercise> composed = [];
  String zoneF = 'All', equipF = 'Mine';
  bool showAdd = false;

  int zoneCount(String z) => composed.where((e) => e.zone == z).length;
  List<String> get zonesUsed => composed.map((e) => e.zone).toSet().toList();

  bool canAdd(CatalogExercise ex) {
    if (composed.length >= 6) return false;
    if (composed.any((e) => e.n == ex.n)) return false;
    if (zoneCount(ex.zone) >= 2) return false;
    return zonesUsed.contains(ex.zone) || zonesUsed.length < 3;
  }

  bool get isValid => composed.length == 6 && zonesUsed.length == 3 && zonesUsed.every((z) => zoneCount(z) == 2);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final catalog = store.catalog;
    // Un exercice perso supprimé ne reste pas dans la sélection
    composed.removeWhere((e) => !catalog.any((x) => x.n == e.n));
    final equips = catalog.map((e) => e.equip).toSet().toList();
    if (equipF != 'All' && equipF != 'Mine' && !equips.contains(equipF)) equipF = 'All';
    final mine = Equipment.of(store.settings);
    final list = catalog
        .where((e) => (zoneF == 'All' || e.zone == zoneF) && (equipF == 'All' || (equipF == 'Mine' ? mine.canDo(e) : e.equip == equipF)))
        .toList();

    Widget summary;
    if (isValid) {
      summary = const Text('✓ Séance prête : 3 zones, 2 exercices par zone.', style: TextStyle(color: TojiColors.ok));
    } else if (composed.isEmpty) {
      summary = Text('Ajoute 6 exercices pour composer ta séance.', style: TextStyle(color: c.sub));
    } else {
      final breakdown = zonesOrder.where((z) => zoneCount(z) > 0).map((z) => '$z ${zoneCount(z)}/2').join(' · ');
      final missing = zonesUsed.length < 3 ? ' Il faut ${3 - zonesUsed.length} zone(s) de plus.' : '';
      summary = Text('Sélection ${composed.length}/6 — $breakdown.$missing', style: TextStyle(color: c.sub));
    }

    return ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Catalogue', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text('Compose ta séance : 6 exercices, 3 zones, 2 exercices par zone.', style: TextStyle(color: c.sub, fontSize: 13)),
          const SizedBox(height: 10),
          DefaultTextStyle.merge(style: const TextStyle(fontSize: 13), child: summary),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: _dropdown(
                value: zoneF,
                items: {'All': 'Toutes les zones', for (final z in zonesOrder) z: z},
                onChanged: (v) => setState(() => zoneF = v),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _dropdown(
                value: equipF,
                items: {'Mine': 'Mon matériel', 'All': 'Tout matériel', for (final q in equips) q: q},
                onChanged: (v) => setState(() => equipF = v),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          if (list.isEmpty) Padding(padding: const EdgeInsets.all(8), child: Text('Aucun exercice pour ce filtre.', style: TextStyle(color: c.sub, fontSize: 13))),
          for (final ex in list) _row(context, store, ex),
          const SizedBox(height: 14),
          PrimaryButton('Lancer la séance composée', onPressed: isValid ? () => _launch(context) : null),
          const SizedBox(height: 8),
          GhostButton('Vider la sélection', onPressed: composed.isEmpty ? null : () => setState(composed.clear)),
          const SizedBox(height: 8),
          GhostButton(showAdd ? 'Fermer le formulaire' : '+ Ajouter un exercice au catalogue', onPressed: () => setState(() => showAdd = !showAdd)),
          if (showAdd) _AddExerciseForm(equips: equips, onSaved: () => setState(() => showAdd = false)),
        ]),
      ),
    ]);
  }

  Widget _dropdown({required String value, required Map<String, String> items, required ValueChanged<String> onChanged}) =>
      DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        items: items.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: (v) => onChanged(v ?? 'All'),
      );

  Widget _row(BuildContext context, AppStore store, CatalogExercise ex) {
    final c = context.toji;
    final inSel = composed.any((e) => e.n == ex.n);
    final ok = inSel || canAdd(ex);
    final small = OutlinedButton.styleFrom(
      foregroundColor: c.accent1,
      side: BorderSide(color: c.glassBorder),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      visualDensity: VisualDensity.compact,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.glassBorder))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [
              TextSpan(text: ex.n, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              if (ex.custom) TextSpan(text: '  perso', style: TextStyle(fontSize: 10, color: c.accent1)),
            ])),
            Text('${ex.zone} · ${ex.equip} · ${ex.sets} séries · ${ex.range}', style: TextStyle(fontSize: 12, color: c.sub)),
          ]),
        ),
        const SizedBox(width: 8),
        inSel
            ? OutlinedButton(style: small, onPressed: () => setState(() => composed.removeWhere((e) => e.n == ex.n)), child: const Text('Retirer'))
            : Opacity(
                opacity: ok ? 1 : 0.35,
                child: OutlinedButton(style: small, onPressed: ok ? () => setState(() => composed.add(ex)) : null, child: const Text('Ajouter')),
              ),
        if (ex.custom) ...[
          const SizedBox(width: 6),
          OutlinedButton(
            style: small.copyWith(foregroundColor: const WidgetStatePropertyAll(TojiColors.danger)),
            onPressed: () async {
              if (await confirmDialog(context, 'Supprimer cet exercice perso du catalogue ?', yes: 'Supprimer')) {
                store.removeCustomExercise(ex.n);
              }
            },
            child: const Text('Suppr.'),
          ),
        ],
      ]),
    );
  }

  void _launch(BuildContext context) {
    final day = DayTemplate(name: 'Composée — ${zonesUsed.join(' + ')}', ex: composed.map((e) => e.toExercise()).toList());
    setState(composed.clear);
    context.read<ActiveSession>().start(day, label: 'Composée');
    widget.onLaunched();
  }
}

class _AddExerciseForm extends StatefulWidget {
  final List<String> equips;
  final VoidCallback onSaved;
  const _AddExerciseForm({required this.equips, required this.onSaved});
  @override
  State<_AddExerciseForm> createState() => _AddExerciseFormState();
}

class _AddExerciseFormState extends State<_AddExerciseForm> {
  final name = TextEditingController(), sets = TextEditingController(), range = TextEditingController(), dur = TextEditingController();
  String zone = zonesOrder.first, equip = '';
  bool timed = false;

  @override
  void dispose() {
    for (final c in [name, sets, range, dur]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final store = context.read<AppStore>();
    final n = name.text.trim(), q = equip.trim();
    if (n.isEmpty) return showToast(context, "Donne un nom à l'exercice.");
    if (q.isEmpty) return showToast(context, 'Indique le matériel (ex. Poids du corps, Machine).');
    if (store.catalog.any((e) => e.n.toLowerCase() == n.toLowerCase())) return showToast(context, 'Cet exercice existe déjà dans le catalogue.');
    final d = int.tryParse(dur.text) ?? 30;
    final r = range.text.trim().isNotEmpty ? range.text.trim() : (timed ? '$d sec' : '8–12');
    store.addCustomExercise(CatalogExercise(n, zone, q, int.tryParse(sets.text) ?? 3, r, timed: timed, dur: d, custom: true));
    showToast(context, '$n ajouté au catalogue.');
    widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    Widget gap() => const SizedBox(height: 8);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: c.glassBorder), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        TextField(controller: name, decoration: const InputDecoration(hintText: "Nom de l'exercice")),
        gap(),
        DropdownButtonFormField<String>(
          value: zone,
          items: zonesOrder.map((z) => DropdownMenuItem(value: z, child: Text(z))).toList(),
          onChanged: (v) => setState(() => zone = v ?? zone),
        ),
        gap(),
        Autocomplete<String>(
          optionsBuilder: (v) => widget.equips.where((q) => q.toLowerCase().contains(v.text.toLowerCase())),
          onSelected: (v) => equip = v,
          fieldViewBuilder: (ctx, ctl, focus, submit) => TextField(
            controller: ctl,
            focusNode: focus,
            onChanged: (v) => equip = v,
            decoration: const InputDecoration(hintText: 'Matériel (ex. Machine, Haltères)'),
          ),
        ),
        gap(),
        TextField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Nombre de séries (ex. 3)')),
        gap(),
        SegmentedButton<bool>(
          segments: const [ButtonSegment(value: false, label: Text('Répétitions')), ButtonSegment(value: true, label: Text('Chrono'))],
          selected: {timed},
          onSelectionChanged: (s) => setState(() => timed = s.first),
        ),
        gap(),
        TextField(controller: range, decoration: const InputDecoration(hintText: 'Fourchette (ex. 10–15)')),
        if (timed) ...[
          gap(),
          TextField(controller: dur, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Durée par série en secondes')),
        ],
        const SizedBox(height: 12),
        PrimaryButton('Enregistrer dans le catalogue', onPressed: _save),
      ]),
    );
  }
}
