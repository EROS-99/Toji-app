import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/defaults.dart';
import '../data/store.dart';
import '../logic/stats.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import 'report_screen.dart';

Color hexColor(String? h, Color fallback) {
  final v = int.tryParse((h ?? '').replaceFirst('#', ''), radix: 16);
  return v == null ? fallback : Color(0xFF000000 | v);
}

/// Objectifs du mois : 3 barres verticales
class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final slots = store.settings.goalSlots;
    return ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Objectifs du mois', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < 3; i++) Expanded(child: _bar(context, store, slots[i], i)),
          ]),
          const SizedBox(height: 12),
          Text('Chaque barre suit un exercice ou une famille. Tu règles les objectifs ci-dessous.', style: TextStyle(fontSize: 12, color: c.sub)),
          const SizedBox(height: 12),
          GhostButton('Régler les objectifs', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoalSettingsPage()))),
        ]),
      ),
    ]);
  }

  Widget _bar(BuildContext context, AppStore store, GoalSlot? s, int i) {
    final c = context.toji;
    final set = s != null && s.ex.isNotEmpty && s.target > 0;
    final total = set ? goalProgress(s, store.sessions) : 0;
    final pct = set ? (total / s.target).clamp(0.0, 1.0) : 0.0;
    final unit = set && goalIsTimed(s.ex) ? ' s' : ' reps';
    final small = TextStyle(fontSize: 11, color: c.sub);
    return Column(children: [
      Text(set ? '$total / ${s.target}' : ' ', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 6),
      Container(
        width: 38,
        height: 160,
        alignment: Alignment.bottomCenter,
        decoration: BoxDecoration(color: c.glass, border: Border.all(color: c.glassBorder), borderRadius: BorderRadius.circular(12)),
        child: FractionallySizedBox(
          heightFactor: pct,
          child: Container(decoration: BoxDecoration(color: hexColor(s?.color, hexColor(slotColors[i], c.accent1)), borderRadius: BorderRadius.circular(11))),
        ),
      ),
      const SizedBox(height: 6),
      Text(set ? goalLabel(s.ex) : 'Barre ${i + 1}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      Text(set ? '${(pct * 100).round()} %' : '—', style: small),
      Text(
        !set ? 'Pas encore réglée' : (total >= s.target ? 'Objectif atteint' : 'Il te reste ${s.target - total}$unit'),
        textAlign: TextAlign.center,
        style: small,
      ),
    ]);
  }
}

/// Réglage des 3 objectifs et de celui affiché à l'accueil
class GoalSettingsPage extends StatefulWidget {
  const GoalSettingsPage({super.key});
  @override
  State<GoalSettingsPage> createState() => _GoalSettingsPageState();
}

class _GoalSettingsPageState extends State<GoalSettingsPage> {
  late List<String?> ex;
  late List<TextEditingController> targets;
  late List<String> colors;
  late int home;

  @override
  void initState() {
    super.initState();
    final st = context.read<AppStore>().settings;
    final slots = st.goalSlots;
    ex = [for (final s in slots) s?.ex];
    targets = [for (final s in slots) TextEditingController(text: s != null && s.target > 0 ? '${s.target}' : '')];
    colors = [for (var i = 0; i < 3; i++) slots[i]?.color ?? slotColors[i]];
    home = st.homeGoal.clamp(0, 2);
  }

  @override
  void dispose() {
    for (final t in targets) {
      t.dispose();
    }
    super.dispose();
  }

  static const _choices = ['#34D27B', '#F5A524', '#7C8CF9', '#22D3EE', '#F87171', '#E879F9', '#FACC15', '#FFFFFF'];

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final c = context.toji;
    return Container(
      color: c.bg1,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Objectifs du mois')),
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
          Glass(
            margin: const EdgeInsets.only(bottom: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("Objectif affiché à l'accueil", style: TextStyle(fontSize: 12, color: c.sub)),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                value: home,
                items: [
                  for (var i = 0; i < 3; i++)
                    DropdownMenuItem(value: i, child: Text('Barre ${i + 1}${ex[i] != null ? ' · ${goalLabel(ex[i]!)}' : ''}', overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => home = v ?? 0),
              ),
            ]),
          ),
          for (var i = 0; i < 3; i++)
            Glass(
              margin: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Barre ${i + 1}', style: TextStyle(fontSize: 12, color: c.sub)),
                const SizedBox(height: 6),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: c.text, side: BorderSide(color: c.glassBorder), minimumSize: const Size.fromHeight(46), alignment: Alignment.centerLeft),
                  onPressed: () async {
                    final k = await pickExerciseKey(context, store.catalog, title: 'Barre ${i + 1}');
                    if (k != null) setState(() => ex[i] = k);
                  },
                  child: Text(ex[i] == null ? 'Choisir un exercice' : goalLabel(ex[i]!)),
                ),
                const SizedBox(height: 8),
                TextField(controller: targets[i], keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Objectif du mois')),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final h in _choices)
                    GestureDetector(
                      onTap: () => setState(() => colors[i] = h),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: hexColor(h, c.accent1),
                          shape: BoxShape.circle,
                          border: Border.all(color: colors[i] == h ? c.text : Colors.transparent, width: 2.5),
                        ),
                      ),
                    ),
                ]),
              ]),
            ),
          PrimaryButton('Enregistrer les objectifs', onPressed: () {
            final mk = monthKey(DateTime.now());
            store.updateSettings((s) {
              s.goalSlots = [
                for (var i = 0; i < 3; i++)
                  (ex[i] != null && (int.tryParse(targets[i].text) ?? 0) > 0)
                      ? GoalSlot(ex: ex[i]!, target: int.parse(targets[i].text), month: mk, color: colors[i])
                      : null,
              ];
              s.homeGoal = home;
            });
            showToast(context, 'Objectifs enregistrés.');
            Navigator.pop(context);
          }),
        ]),
      ),
    );
  }
}
