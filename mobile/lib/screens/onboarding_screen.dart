import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/defaults.dart';
import '../data/equipment.dart';
import '../data/onboarding.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/equipment_picker.dart';
import '../widgets/glass.dart';
import 'program_screen.dart';

/// Première connexion : jours, objectif, niveau et exercices → programme propre au compte
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  @override
  void initState() {
    super.initState();
    final st = context.read<AppStore>().settings;
    if (!Equipment.unset(st)) {
      final e = Equipment.of(st);
      place = e.place;
      equip = {...e.items};
      _resuggest();
    }
  }

  String model = '';
  final days = <int>{};
  String goal = 'full', level = 'debutant';
  String place = 'maison';
  Set<String> equip = {};
  late Set<String> exercises = {...onbSuggest['full']!};

  void _resuggest() => exercises = {...suggestFor(goal, place, equip)};

  void _finish(Program p, List<int> d, {String g = 'full', String l = 'debutant'}) {
    final store = context.read<AppStore>();
    store.updateProgram((cur) {
      cur.templates = p.templates;
      cur.dayMap = p.dayMap;
    });
    store.updateSettings((s) {
      s.raw['onboarded'] = true;
      s.raw['place'] = place;
      s.raw['equipment'] = equip.toList();
      s.raw['trainingDays'] = d;
      s.raw['goal'] = g;
      s.raw['level'] = l;
      s.raw['notifEnabled'] = {for (var i = 0; i < 7; i++) '$i': d.contains(i)};
    });
    showToast(context, d.isNotEmpty ? 'Programme prêt. Tu peux le modifier dans Réglages.' : 'Tu pourras choisir tes jours dans Réglages.');
    Navigator.pop(context);
  }

  void _skip() {
    context.read<AppStore>().updateSettings((s) {
      s.raw['onboarded'] = true;
      s.raw['place'] = place;
      s.raw['equipment'] = equip.toList();
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    final eq = Equipment(place, equip);
    final catalog = context.watch<AppStore>().catalog.where(eq.canDo).toList();
    Widget chip(String label, bool on, VoidCallback tap) => FilterChip(
          label: Text(label, style: TextStyle(fontSize: 12, color: on ? const Color(0xFF0B0E17) : c.text)),
          selected: on,
          showCheckmark: false,
          selectedColor: c.accent1,
          backgroundColor: c.glass,
          side: BorderSide(color: c.glassBorder),
          onSelected: (_) => tap(),
        );
    Widget chips(List<Widget> w) => Wrap(spacing: 6, runSpacing: 6, children: w);
    const order = [(1, 'Lun'), (2, 'Mar'), (3, 'Mer'), (4, 'Jeu'), (5, 'Ven'), (6, 'Sam'), (0, 'Dim')];

    return Container(
      color: c.bg1,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Ton programme'), automaticallyImplyLeading: false),
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 32), children: [
          Glass(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Réponds à quelques questions, TOJI construit ton programme. Tu pourras tout changer ensuite.', style: TextStyle(color: c.sub, fontSize: 13)),
              const SectionTitle('Où t’entraînes-tu ?'),
              EquipmentPicker(
                place: place,
                items: equip,
                onChanged: (p, i) => setState(() {
                  place = p;
                  equip = i;
                  _resuggest();
                }),
              ),
              const SectionTitle('Partir d’un modèle ?'),
              chips([
                chip('Aucun, je construis', model.isEmpty, () => setState(() => model = '')),
                for (final m in presetModels) chip(m.$2, model == m.$1, () => setState(() => model = m.$1)),
              ]),
              if (model.isEmpty) ...[
                const SectionTitle('Tes jours d’entraînement'),
                chips([for (final (d, l) in order) chip(l, days.contains(d), () => setState(() => days.contains(d) ? days.remove(d) : days.add(d)))]),
                const SectionTitle('Ton objectif'),
                chips([
                  for (final e in onbGoals.entries)
                    chip(e.value, goal == e.key, () => setState(() {
                          goal = e.key;
                          _resuggest();
                        })),
                ]),
                const SectionTitle('Ton niveau'),
                chips([for (final e in onbLevels.entries) chip(e.value, level == e.key, () => setState(() => level = e.key))]),
                const SectionTitle('Tes exercices'),
                for (final z in zonesOrder)
                  if (catalog.any((e) => e.zone == z)) ...[
                    Padding(padding: const EdgeInsets.only(top: 6, bottom: 6), child: Text(z, style: TextStyle(fontSize: 12, color: c.sub))),
                    chips([
                      for (final e in catalog.where((e) => e.zone == z))
                        chip(e.n, exercises.contains(e.n), () => setState(() => exercises.contains(e.n) ? exercises.remove(e.n) : exercises.add(e.n))),
                    ]),
                  ],
              ],
              const SizedBox(height: 18),
              PrimaryButton('Créer mon programme', onPressed: () {
                if (model.isNotEmpty) {
                  final p = presetModels.firstWhere((m) => m.$1 == model).$3();
                  final d = [for (final (day, _) in order) if (!p.dayProgram(day).rest) day];
                  return _finish(p, d);
                }
                if (days.isEmpty) return showToast(context, "Choisis au moins un jour, ou passe pour l'instant.");
                if (exercises.isEmpty) return showToast(context, 'Choisis au moins un exercice.');
                final ordered = catalog.map((e) => e.n).where(exercises.contains).toSet().toList();
                if (ordered.isEmpty) return showToast(context, 'Choisis au moins un exercice faisable avec ton matériel.');
                _finish(buildOnboardingProgram(goal, level, days.toList(), ordered), days.toList(), g: goal, l: level);
              }),
              const SizedBox(height: 8),
              GhostButton('Passer pour l’instant', onPressed: _skip),
            ]),
          ),
        ]),
      ),
    );
  }
}
