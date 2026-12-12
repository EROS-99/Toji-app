import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import 'catalogue_screen.dart';
import 'program_screen.dart';
import 'session_screen.dart';

/// Onglet Entraînement : mon programme (jours et séances) et le catalogue d'exercices
class TrainingTab extends StatelessWidget {
  const TrainingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    const subs = ['program', 'catalogue'];
    final cur = subs.indexOf(store.pref('toji_training_sub') ?? 'program').clamp(0, 1);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            segments: const [ButtonSegment(value: 0, label: Text('Mon programme')), ButtonSegment(value: 1, label: Text('Catalogue'))],
            selected: {cur},
            showSelectedIcon: false,
            onSelectionChanged: (s) => store.setPref('toji_training_sub', subs[s.first]),
          ),
        ),
      ),
      Expanded(
        child: IndexedStack(index: cur, children: [
          const ProgramScreen(embedded: true),
          CatalogueScreen(onLaunched: () => openActiveSession(context)),
        ]),
      ),
    ]);
  }
}
