import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/defaults.dart';
import '../data/equipment.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/share_sheet.dart';
import '../widgets/summary_sheet.dart';
import 'onboarding_screen.dart';

const dayOrder = [1, 2, 3, 4, 5, 6, 0];

/// Programmes prêts à l'emploi
final presetModels = <(String, String, Program Function())>[
  ('prog4', 'Mon programme 4 jours', defaultProgram),
];

/// Mon programme : quelle séance chaque jour, et le contenu de chaque séance.
/// Chaque changement est enregistré sur le téléphone et dans le compte.
class ProgramScreen extends StatefulWidget {
  /// true dans l'onglet Entraînement (sans barre de titre), false en page à part
  final bool embedded;
  const ProgramScreen({super.key, this.embedded = false});
  @override
  State<ProgramScreen> createState() => _ProgramScreenState();
}

class _ProgramScreenState extends State<ProgramScreen> {
  String? selectedId;
  final newName = TextEditingController();
  String presetId = presetModels.first.$1;

  @override
  void dispose() {
    newName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final prog = store.program;
    final workIds = prog.templates.keys.where((id) => !prog.templates[id]!.rest).toList();
    if (selectedId == null || !workIds.contains(selectedId)) selectedId = workIds.isEmpty ? null : workIds.first;
    final tpl = selectedId == null ? null : prog.templates[selectedId]!;

    return Container(
      color: widget.embedded ? Colors.transparent : c.bg1,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: widget.embedded ? null : AppBar(backgroundColor: Colors.transparent, title: const Text('Mon programme')),
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 32), children: [
          // Jours → séance
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Semaine', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              for (final d in dayOrder)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    SizedBox(width: 96, child: Text(dayNames[d], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: prog.templates.containsKey(prog.dayMap[d]) ? prog.dayMap[d] : null,
                        isExpanded: true,
                        items: [
                          for (final e in prog.templates.entries) DropdownMenuItem(value: e.key, child: Text(e.value.name, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) {
                          if (v != null) store.updateProgram((p) => p.dayMap[d] = v);
                        },
                      ),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          // Contenu d'une séance
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Séances', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (workIds.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: selectedId,
                  isExpanded: true,
                  items: [for (final id in workIds) DropdownMenuItem(value: id, child: Text(prog.templates[id]!.name, overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() => selectedId = v),
                ),
              const SizedBox(height: 8),
              if (tpl == null)
                Text('Crée une séance ci-dessous pour commencer.', style: TextStyle(color: c.sub, fontSize: 13))
              else if (tpl.ex.isEmpty)
                Text('Aucun exercice.', style: TextStyle(color: c.sub, fontSize: 13))
              else
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorder: (from, to) => store.updateProgram((p) {
                    final list = p.templates[selectedId]!.ex;
                    if (to > from) to--;
                    list.insert(to, list.removeAt(from));
                  }),
                  children: [
                    for (var i = 0; i < tpl.ex.length; i++)
                      Container(
                        key: ValueKey('${selectedId}_${i}_${tpl.ex[i].n}'),
                        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.glassBorder))),
                        child: Row(children: [
                          ReorderableDragStartListener(index: i, child: Padding(padding: const EdgeInsets.all(8), child: Icon(Icons.drag_indicator, color: c.sub))),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(tpl.ex[i].n, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                              Text('${tpl.ex[i].timed ? 'Chrono' : 'Rep'}${isLoaded(tpl.ex[i], store.catalog) ? ' · kg' : ''} · ${tpl.ex[i].sets} séries · ${tpl.ex[i].range}', style: TextStyle(fontSize: 12, color: c.sub)),
                            ]),
                          ),
                          IconButton(icon: Icon(Icons.info_outline, size: 20, color: c.accent1), onPressed: () => showGuide(context, tpl.ex[i].n, tpl.ex[i].note)),
                          IconButton(icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => _editExercise(context, store, i)),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20, color: TojiColors.danger),
                            onPressed: () async {
                              if (await confirmDialog(context, 'Retirer « ${tpl.ex[i].n} » de cette séance ?', yes: 'Retirer')) {
                                store.updateProgram((p) => p.templates[selectedId]!.ex.removeAt(i));
                              }
                            },
                          ),
                        ]),
                      ),
                  ],
                ),
              if (tpl != null) ...[
                const SizedBox(height: 12),
                GhostButton('+ Ajouter un exercice', onPressed: () => _editExercise(context, store, null)),
                const SizedBox(height: 8),
                GhostButton('Partager cette séance', onPressed: () => showShareSheet(context, name: tpl.name, template: {'name': tpl.name, 'ex': tpl.ex.map((e) => e.toJson()).toList()})),
                const SizedBox(height: 8),
                GhostButton('Renommer cette séance', onPressed: () => _rename(context, store, tpl)),
                const SizedBox(height: 8),
                GhostButton('Supprimer cette séance', danger: true, onPressed: () => _deleteTemplate(context, store)),
              ],
              const SectionTitle('Nouvelle séance'),
              TextField(controller: newName, decoration: const InputDecoration(hintText: 'Nom (ex. Dos + Biceps)')),
              const SizedBox(height: 8),
              PrimaryButton('Créer la séance', onPressed: () {
                final n = newName.text.trim();
                if (n.isEmpty) return showToast(context, 'Donne un nom à la séance.');
                final id = 't_${DateTime.now().millisecondsSinceEpoch}';
                store.updateProgram((p) => p.templates[id] = DayTemplate(name: n, ex: []));
                newName.clear();
                setState(() => selectedId = id);
                showToast(context, 'Séance créée — assigne-la à un jour ci-dessus.');
              }),
            ]),
          ),
          const SizedBox(height: 14),
          // Modèles prêts à l'emploi
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Modèles prêts à l’emploi', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: presetId,
                items: [for (final m in presetModels) DropdownMenuItem(value: m.$1, child: Text(m.$2))],
                onChanged: (v) => setState(() => presetId = v ?? presetId),
              ),
              const SizedBox(height: 8),
              GhostButton('Refaire le questionnaire', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingScreen()))),
              const SizedBox(height: 8),
              GhostButton('Charger ce modèle', onPressed: () async {
                final m = presetModels.firstWhere((x) => x.$1 == presetId);
                if (!await confirmDialog(context, 'Charger « ${m.$2} » remplace ton programme actuel. Continuer ?', yes: 'Charger')) return;
                final p = m.$3();
                store.updateProgram((cur) {
                  cur.templates = p.templates;
                  cur.dayMap = p.dayMap;
                });
                setState(() => selectedId = null);
                if (context.mounted) showToast(context, 'Modèle chargé.');
              }),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _rename(BuildContext context, AppStore store, DayTemplate tpl) async {
    final ctl = TextEditingController(text: tpl.name);
    final n = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renommer la séance'),
        content: TextField(controller: ctl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Enregistrer')),
        ],
      ),
    );
    ctl.dispose();
    if (n != null && n.isNotEmpty) store.updateProgram((p) => p.templates[selectedId]!.name = n);
  }

  Future<void> _deleteTemplate(BuildContext context, AppStore store) async {
    final id = selectedId!;
    final usedOn = store.program.dayMap.entries.where((e) => e.value == id).map((e) => dayNames[e.key].toLowerCase()).toList();
    final msg = usedOn.isEmpty
        ? 'Supprimer cette séance ?'
        : 'Cette séance est prévue le ${usedOn.join(', ')}. Ces jours passeront en repos. Supprimer quand même ?';
    if (!await confirmDialog(context, msg, yes: 'Supprimer')) return;
    store.updateProgram((p) {
      var restId = p.templates.entries.where((e) => e.value.rest).map((e) => e.key).firstOrNull;
      if (restId == null) {
        restId = 't_repos';
        p.templates[restId] = DayTemplate(name: 'Repos', rest: true);
      }
      p.templates.remove(id);
      for (final d in p.dayMap.keys.toList()) {
        if (p.dayMap[d] == id) p.dayMap[d] = restId;
      }
    });
    setState(() => selectedId = null);
  }

  Future<void> _editExercise(BuildContext context, AppStore store, int? index) async {
    final current = index == null ? null : store.program.templates[selectedId]!.ex[index];
    final ex = await showDialog<Exercise>(context: context, builder: (_) => ExerciseDialog(initial: current, catalog: store.catalog));
    if (ex == null) return;
    store.updateProgram((p) {
      final list = p.templates[selectedId]!.ex;
      index == null ? list.add(ex) : list[index] = ex;
    });
  }
}

/// Ajouter ou modifier un exercice d'une séance
class ExerciseDialog extends StatefulWidget {
  final Exercise? initial;
  final List<CatalogExercise> catalog;
  const ExerciseDialog({super.key, this.initial, required this.catalog});
  @override
  State<ExerciseDialog> createState() => _ExerciseDialogState();
}

class _ExerciseDialogState extends State<ExerciseDialog> {
  late final name = TextEditingController(text: widget.initial?.n ?? '');
  late final sets = TextEditingController(text: '${widget.initial?.sets ?? 3}');
  late final range = TextEditingController(text: widget.initial?.range ?? '');
  late final dur = TextEditingController(text: '${widget.initial?.dur ?? 30}');
  late final note = TextEditingController(text: widget.initial?.note ?? '');
  late bool timed = widget.initial?.timed ?? false;
  late bool weighted = widget.initial != null && isLoaded(widget.initial!, widget.catalog);

  @override
  void dispose() {
    for (final c in [name, sets, range, dur, note]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sorted = [...widget.catalog]..sort((a, b) => a.zone.compareTo(b.zone) != 0 ? a.zone.compareTo(b.zone) : a.n.compareTo(b.n));
    const gap = SizedBox(height: 8);
    return AlertDialog(
      title: Text(widget.initial == null ? 'Ajouter un exercice' : "Modifier l'exercice"),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            isExpanded: true,
            hint: const Text('— Choisir dans le catalogue —'),
            value: sorted.any((e) => e.n == name.text) ? name.text : null,
            items: [for (final e in sorted) DropdownMenuItem(value: e.n, child: Text('${e.zone} · ${e.n}', overflow: TextOverflow.ellipsis))],
            onChanged: (v) {
              final e = sorted.firstWhere((x) => x.n == v);
              setState(() {
                name.text = e.n;
                sets.text = '${e.sets}';
                range.text = e.range;
                timed = e.timed || isTimedName(e.n);
                weighted = loadedEquip.contains(e.equip);
                if (e.timed) dur.text = '${e.dur}';
              });
            },
          ),
          gap,
          TextField(controller: name, decoration: const InputDecoration(hintText: 'Ou écris le nom')),
          gap,
          SegmentedButton<bool>(
            segments: const [ButtonSegment(value: false, label: Text('Répétitions')), ButtonSegment(value: true, label: Text('Chrono'))],
            selected: {timed},
            onSelectionChanged: (s) => setState(() => timed = s.first),
          ),
          gap,
          TextField(controller: sets, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Séries')),
          gap,
          TextField(controller: range, decoration: InputDecoration(labelText: timed ? 'Consigne affichée (ex : 30–60 sec)' : 'Plage de répétitions (ex : 10–20)')),
          if (!timed)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Avec charge (je note les kg)'),
              value: weighted,
              onChanged: (v) => setState(() => weighted = v),
            ),
          if (timed) ...[
            gap,
            TextField(controller: dur, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Durée du minuteur (secondes)')),
          ],
          gap,
          TextField(controller: note, maxLines: 3, decoration: const InputDecoration(hintText: 'Ta note technique (facultatif)')),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: () {
            final n = name.text.trim();
            if (n.isEmpty) return showToast(context, "Donne un nom à l'exercice.");
            Navigator.pop(
              context,
              Exercise(
                n: n,
                sets: int.tryParse(sets.text) ?? 3,
                range: range.text.trim().isNotEmpty ? range.text.trim() : (timed ? 'secondes' : 'reps'),
                timed: timed,
                dur: int.tryParse(dur.text) ?? 30,
                note: note.text.trim(),
                weighted: weighted && !timed,
              ),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
