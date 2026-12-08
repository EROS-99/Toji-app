import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/active_session.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/glass.dart';
import '../widgets/summary_sheet.dart';
import '../widgets/timer_dialog.dart';
import 'catalogue_screen.dart';
import 'free_session.dart';

/// Onglet Séance : sous-onglets Séance / Catalogue, comme sur le web
class SessionTab extends StatefulWidget {
  final VoidCallback goHome;
  const SessionTab({super.key, required this.goHome});
  @override
  State<SessionTab> createState() => _SessionTabState();
}

class _SessionTabState extends State<SessionTab> {
  int sub = 0;
  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            segments: const [ButtonSegment(value: 0, label: Text('Séance')), ButtonSegment(value: 1, label: Text('Catalogue'))],
            selected: {sub},
            showSelectedIcon: false,
            onSelectionChanged: (s) => setState(() => sub = s.first),
          ),
        ),
      ),
      Expanded(
        child: IndexedStack(index: sub, children: [
          SessionScreen(goHome: widget.goHome),
          CatalogueScreen(onLaunched: () => setState(() => sub = 0)),
        ]),
      ),
    ]);
  }
}

const freeSessionLabel = 'Séance hors programme';

class SessionScreen extends StatelessWidget {
  final VoidCallback goHome;
  const SessionScreen({super.key, required this.goHome});

  @override
  Widget build(BuildContext context) {
    final act = context.watch<ActiveSession>();
    final c = context.toji;
    if (!act.active) {
      return ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 24), children: [
        Glass(
          child: Column(children: [
            Text('Aucune séance en cours', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text("Lance la séance du jour depuis l'accueil.", style: TextStyle(color: c.sub)),
            const SizedBox(height: 14),
            PrimaryButton("Aller à l'accueil", onPressed: goHome),
            const SizedBox(height: 8),
            GhostButton(freeSessionLabel, onPressed: () => openFreeSession(context)),
          ]),
        ),
      ]);
    }
    final day = act.day!;
    return ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 24), children: [
      DayPill(act.pill),
      const SizedBox(height: 6),
      Text(day.name, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 14),
      for (var i = 0; i < day.ex.length; i++) _ExerciseCard(key: ValueKey('${act.startedAt}-$i'), index: i, ex: day.ex[i], onFinish: () => _confirmFinish(context)),
      const SizedBox(height: 18),
      PrimaryButton('Terminer la séance', onPressed: () => _confirmFinish(context)),
      const SizedBox(height: 8),
      GhostButton('Abandonner la séance', onPressed: () async {
        if (await confirmDialog(context, 'Abandonner cette séance ? Les chiffres saisis seront perdus.', yes: 'Abandonner')) {
          act.cancel();
          goHome();
        }
      }),
    ]);
  }

  Future<void> _confirmFinish(BuildContext context) async {
    if (!await confirmDialog(context, 'Terminer et enregistrer la séance ?', yes: 'Terminer', no: 'Continuer')) return;
    if (!context.mounted) return;
    final summary = await context.read<ActiveSession>().finish();
    if (!context.mounted) return;
    if (summary == null) {
      showToast(context, 'Cette séance est déjà enregistrée.');
      goHome();
      return;
    }
    await showSummary(context, summary);
    goHome();
  }
}

class _ExerciseCard extends StatefulWidget {
  final int index;
  final Exercise ex;
  final VoidCallback onFinish;
  const _ExerciseCard({super.key, required this.index, required this.ex, required this.onFinish});
  @override
  State<_ExerciseCard> createState() => _ExerciseCardState();
}

class _ExerciseCardState extends State<_ExerciseCard> {
  late final List<TextEditingController> ctls;
  late final List<TextEditingController> kgs;
  late final bool loaded;

  @override
  void initState() {
    super.initState();
    final act = context.read<ActiveSession>();
    final i = widget.index;
    loaded = act.loaded(i) && !widget.ex.timed;
    ctls = List.generate(widget.ex.sets, (s) => TextEditingController(text: act.values['$i-$s'] ?? ''));
    // Poids : celui déjà saisi, sinon celui de la dernière fois (modifiable)
    kgs = List.generate(widget.ex.sets, (s) {
      var w = act.weights['$i-$s'];
      if (w == null && loaded) {
        w = act.suggestedWeight(i, s);
        if (w.isNotEmpty) act.setWeight(i, s, w);
      }
      return TextEditingController(text: w ?? '');
    });
  }

  @override
  void dispose() {
    for (final c in [...ctls, ...kgs]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _afterSet(int s) async {
    final act = context.read<ActiveSession>();
    act.markDone(widget.index, s);
    if (act.isLastSet(widget.index, s)) {
      widget.onFinish();
    } else {
      await showTimer(context, seconds: context.read<AppStore>().settings.restSeconds, label: 'REPOS');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    final act = context.watch<ActiveSession>();
    final ex = widget.ex;
    return Glass(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(ex.n, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
          IconButton(icon: Icon(Icons.info_outline, color: c.accent1, size: 20), onPressed: () => showGuide(context, ex.n, ex.note)),
        ]),
        Text('${ex.sets} séries · ${ex.range}${loaded ? ' · avec charge' : ''}', style: TextStyle(color: c.sub, fontSize: 12)),
        const SizedBox(height: 10),
        for (var s = 0; s < ex.sets; s++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              SizedBox(width: 56, child: Text('Série ${s + 1}', style: TextStyle(fontSize: 12, color: c.sub))),
              if (loaded) ...[
                SizedBox(
                  width: 78,
                  child: TextField(
                    controller: kgs[s],
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    scrollPadding: const EdgeInsets.only(bottom: 200),
                    decoration: const InputDecoration(hintText: 'kg', suffixText: 'kg'),
                    onChanged: (v) => act.setWeight(widget.index, s, v),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: TextField(
                  controller: ctls[s],
                  keyboardType: TextInputType.number,
                  scrollPadding: const EdgeInsets.only(bottom: 200),
                  decoration: InputDecoration(hintText: ex.timed ? 'secondes' : (loaded ? 'reps' : 'reps (${ex.range})')),
                  onChanged: (v) => act.setValue(widget.index, s, v),
                ),
              ),
              const SizedBox(width: 10),
              if (ex.timed)
                OutlinedButton.icon(
                  icon: const Icon(Icons.timer_outlined, size: 16),
                  label: const Text('Lancer'),
                  style: OutlinedButton.styleFrom(foregroundColor: c.accent1, side: BorderSide(color: c.glassBorder)),
                  onPressed: () async {
                    final typed = int.tryParse(ctls[s].text) ?? 0;
                    final held = await showTimer(context, seconds: typed > 0 ? typed : ex.dur, label: ex.n.toUpperCase());
                    ctls[s].text = '$held';
                    act.setValue(widget.index, s, '$held');
                    if (mounted) await _afterSet(s);
                  },
                )
              else
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: act.done.contains('${widget.index}-$s') ? TojiColors.ok : c.accent1,
                    side: BorderSide(color: c.glassBorder),
                  ),
                  onPressed: () {
                    if (ctls[s].text.isEmpty) return;
                    _afterSet(s);
                  },
                  child: Text(act.done.contains('${widget.index}-$s') ? '✓' : 'OK'),
                ),
            ]),
          ),
      ]),
    );
  }
}
