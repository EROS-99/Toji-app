import 'package:flutter/material.dart';

import '../data/equipment.dart';
import '../theme.dart';

/// Choix du lieu (maison / salle) et du matériel disponible à la maison
class EquipmentPicker extends StatelessWidget {
  final String place;
  final Set<String> items;
  final void Function(String place, Set<String> items) onChanged;
  const EquipmentPicker({super.key, required this.place, required this.items, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    Widget chip(String label, bool on, VoidCallback tap) => FilterChip(
          label: Text(label, style: TextStyle(fontSize: 12, color: on ? const Color(0xFF0B0E17) : c.text)),
          selected: on,
          showCheckmark: false,
          selectedColor: c.accent1,
          backgroundColor: c.glass,
          side: BorderSide(color: c.glassBorder),
          onSelected: (_) => tap(),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in places.entries) chip(e.value, place == e.key, () => onChanged(e.key, items)),
      ]),
      if (place == 'maison') ...[
        const SizedBox(height: 10),
        Text('Ton matériel (le poids du corps est toujours compris) :', style: TextStyle(fontSize: 12, color: c.sub)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final e in homeEquipment.entries)
            chip(e.value, items.contains(e.key), () => onChanged(place, items.contains(e.key) ? ({...items}..remove(e.key)) : {...items, e.key})),
        ]),
        const SizedBox(height: 6),
        Text("Sans haltères, un sac à dos rempli ou des bouteilles d'eau font office de charge.", style: TextStyle(fontSize: 11, color: c.sub)),
      ] else ...[
        const SizedBox(height: 6),
        Text('En salle, tout le catalogue est proposé (machines, barres, haltères).', style: TextStyle(fontSize: 12, color: c.sub)),
      ],
    ]);
  }
}

/// Fenêtre pour indiquer son lieu et son matériel (comptes créés avant cette option)
Future<void> askEquipment(BuildContext context, {required String place, required Set<String> items, required void Function(String, Set<String>) onSave}) {
  var p = place;
  var i = {...items};
  return showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Où t’entraînes-tu ?'),
        content: SingleChildScrollView(
          child: EquipmentPicker(place: p, items: i, onChanged: (np, ni) => setState(() {
                p = np;
                i = ni;
              })),
        ),
        actions: [
          FilledButton(
            onPressed: () {
              onSave(p, i);
              Navigator.pop(ctx);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    ),
  );
}
