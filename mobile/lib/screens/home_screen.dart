import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../data/active_session.dart';
import '../data/defaults.dart';
import '../data/equipment.dart';
import '../data/reminders.dart';
import '../data/store.dart';
import '../logic/stats.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/equipment_picker.dart';
import '../widgets/glass.dart';
import '../widgets/summary_sheet.dart';
import '../widgets/calendar_dialog.dart';
import 'free_session.dart';
import 'goals_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback openSession;
  const HomeScreen({super.key, required this.openSession});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool bannerDismissed = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final c = context.toji;
    final now = DateTime.now();
    final today = weekday0(now);
    final day = store.dayProgram(today);
    final sessions = store.sessions;
    final doneToday = sessions.where((s) => localKey(s.date) == localKey(now)).toList();
    final real = sessions.where((s) => !s.skip).toList();
    final streak = computeStreak(sessions, store.program);

    String title, sub;
    var showStart = !day.rest, showSkip = !day.rest;
    if (doneToday.isNotEmpty) {
      final realToday = doneToday.where((s) => !s.skip).toList();
      title = realToday.isNotEmpty ? "Séance faite aujourd'hui" : "Jour sauté aujourd'hui";
      sub = realToday.isNotEmpty ? '✓ ${realToday.last.dayName ?? 'Séance'} enregistrée. Bien joué.' : "Tu as marqué aujourd'hui comme jour de voyage.";
      showStart = showSkip = false;
    } else if (day.rest) {
      title = 'Jour de repos';
      sub = 'Marche, étirements légers si tu veux. Profites-en.';
    } else {
      title = day.name;
      sub = "${day.ex.length} exercices au programme aujourd'hui.";
    }

    final reminder = reminderTime(store.settings, today);
    var showBanner = false;
    if (reminder != null && !day.rest && doneToday.isEmpty && !bannerDismissed) {
      final p = reminder.split(':');
      showBanner = now.isAfter(DateTime(now.year, now.month, now.day, int.tryParse(p[0]) ?? 19, int.tryParse(p.length > 1 ? p[1] : '0') ?? 0));
    }

    final act = context.watch<ActiveSession>();
    if (act.active) {
      showStart = false;
    }

    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 24), children: [
      if (act.active)
        Glass(
          margin: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Séance en cours', style: TextStyle(fontSize: 12, color: c.sub)),
            Text(act.day!.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            PrimaryButton('Reprendre la séance', onPressed: widget.openSession),
          ]),
        ),
      if (Equipment.unset(store.settings))
        GestureDetector(
          onTap: () => askEquipment(context, place: 'maison', items: {}, onSave: (p, i) => store.updateSettings((s) {
                s.raw['place'] = p;
                s.raw['equipment'] = i.toList();
              })),
          child: Glass(
            margin: const EdgeInsets.only(bottom: 12),
            child: Row(children: [
              Icon(Icons.fitness_center, color: c.accent1),
              const SizedBox(width: 10),
              const Expanded(child: Text('Dis-nous où tu t’entraînes et avec quel matériel : le catalogue et les poids s’adapteront.', style: TextStyle(fontSize: 13))),
              Icon(Icons.chevron_right, color: c.sub),
            ]),
          ),
        ),
      if (showBanner)
        Glass(
          margin: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            const Icon(Icons.alarm, color: Color(0xFFF5A524)),
            const SizedBox(width: 10),
            Expanded(child: Text("C'est l'heure de ta séance « ${day.name} ». Tu as encore jusqu'à minuit.", style: const TextStyle(fontSize: 13))),
            IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => bannerDismissed = true)),
          ]),
        ),
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DayPill(dayNames[today]),
          const SizedBox(height: 10),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(sub, style: TextStyle(color: c.sub, fontSize: 14)),
          const SizedBox(height: 16),
          if (showStart)
            PrimaryButton('Commencer la séance', onPressed: () {
              context.read<ActiveSession>().start(day);
              widget.openSession();
            }),
          if (showStart) const SizedBox(height: 8),
          GhostButton('Autre chose…', onPressed: () => _moreActions(context, store, day, today, showSkip)),
        ]),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(child: _stat(context, '${real.where((s) => !s.date.isBefore(weekStart())).length}', 'cette semaine')),
        const SizedBox(width: 10),
        Expanded(child: _stat(context, '${real.length}', 'séances au total')),
      ]),
      const SectionTitle('Ta semaine'),
      GestureDetector(
        onTap: () => showStreakCalendar(context),
        child: Glass(child: _StreakWeek(sessions: sessions, program: store.program, streak: streak)),
      ),
      const SectionTitle('Objectif du mois'),
      GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoalSettingsPage())),
        child: _GoalCard(store: store),
      ),
    ]);
  }

  Widget _stat(BuildContext context, String v, String l) => Glass(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(children: [
          Text(v, style: Theme.of(context).textTheme.titleLarge!.copyWith(fontSize: 20)),
          Text(l, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: context.toji.sub)),
        ]),
      );

  /// Actions moins fréquentes, regroupées pour garder l'accueil simple
  Future<void> _moreActions(BuildContext context, AppStore store, DayTemplate day, int today, bool canSkip) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.toji.bg2,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.dashboard_customize_outlined),
            title: const Text('Séance libre'),
            subtitle: const Text('Choisir mes exercices pour aujourd’hui'),
            onTap: () => Navigator.pop(ctx, 'free'),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Rattraper une séance passée'),
            subtitle: const Text('Enregistrer une séance faite un autre jour'),
            onTap: () => Navigator.pop(ctx, 'catchup'),
          ),
          if (canSkip)
            ListTile(
              leading: const Icon(Icons.flight_takeoff),
              title: const Text('En voyage aujourd’hui'),
              subtitle: const Text('Sauter la séance sans casser ma série'),
              onTap: () => Navigator.pop(ctx, 'skip'),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case 'free':
        if (await openFreeSession(context)) widget.openSession();
      case 'catchup':
        await _catchup(context, store);
      case 'skip':
        if (!await confirmDialog(context, 'Marquer aujourd’hui comme jour de voyage ? Ta série est préservée.', yes: 'Sauter')) return;
        await store.addSession(Session(id: '', date: DateTime.now(), day: today, dayName: day.name, skip: true));
        if (context.mounted) showToast(context, 'Jour sauté — ta série est préservée.');
    }
  }

  /// Rattrapage : on choisit la date puis la séance faite ce jour-là
  Future<void> _catchup(BuildContext context, AppStore store) async {
    final now = DateTime.now();
    final date = await showDatePicker(context: context, firstDate: now.subtract(const Duration(days: 365)), lastDate: now, initialDate: now);
    if (date == null || !context.mounted) return;
    final dow = weekday0(date);
    final planned = store.dayProgram(dow);
    final tpls = store.program.templates.values.where((t) => !t.rest && t.ex.isNotEmpty).toList();
    const freeMarker = '__free__', textMarker = '__text__';
    final chosen = await showDialog<DayTemplate>(
      context: context,
      builder: (ctx) => SimpleDialog(title: const Text('Quelle séance ?'), children: [
        if (planned.rest) const Padding(padding: EdgeInsets.symmetric(horizontal: 24), child: Text('Ce jour-là était un repos dans ton programme.')),
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, DayTemplate(name: freeMarker)), child: const Text('Séance hors programme')),
        SimpleDialogOption(onPressed: () => Navigator.pop(ctx, DayTemplate(name: textMarker)), child: const Text('Coller mes chiffres (texte)')),
        if (!planned.rest) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, planned), child: Text('Séance prévue : ${planned.name}')),
        for (final t in tpls) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, t), child: Text(t.name)),
      ]),
    );
    if (chosen == null || !context.mounted) return;
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    if (chosen.name == textMarker) {
      final ctl = TextEditingController();
      final txt = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Coller mes chiffres'),
          content: TextField(controller: ctl, maxLines: 6, decoration: const InputDecoration(hintText: 'Une ligne par exercice, par ex. :\nPompes: 15,12,10\nSquats: 20,20,18')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Enregistrer')),
          ],
        ),
      );
      ctl.dispose();
      if (txt == null || !context.mounted) return;
      final entries = parseImportText(txt);
      if (entries.isEmpty) return showToast(context, 'Format non reconnu. Exemple : Pompes: 15,12,10');
      await store.addSession(Session(id: '', date: DateTime.parse('${dateStr}T12:00:00'), day: dow, dayName: planned.name, entries: entries));
      if (context.mounted) showToast(context, 'Séance du ${DateFormat('d MMMM', 'fr_FR').format(date)} enregistrée.');
      return;
    }
    if (chosen.name == freeMarker) {
      if (await openFreeSession(context, overrideDate: dateStr, overrideDow: dow)) widget.openSession();
      return;
    }
    context.read<ActiveSession>().start(chosen, overrideDow: dow, overrideDate: dateStr);
    widget.openSession();
  }
}

class _StreakWeek extends StatelessWidget {
  final List<Session> sessions;
  final Program program;
  final StreakInfo streak;
  const _StreakWeek({required this.sessions, required this.program, required this.streak});

  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    final byKey = groupByDay(sessions);
    final mon = weekStart();
    const labels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (var i = 0; i < 7; i++)
          Builder(builder: (_) {
            final d = DateTime(mon.year, mon.month, mon.day + i);
            final st = dayStatus(d, byKey, program);
            final (Color bg, Color fg, String icon, Border? border) = switch (st) {
              DayStatus.done => (const Color(0xFF9EF0B8), const Color(0xFF0B0E17), '✓', null),
              DayStatus.free => (const Color(0xFF8B6CF6), Colors.white, '✓', null),
              DayStatus.skip => (Colors.transparent, c.sub, '↷', Border.all(color: c.sub)),
              DayStatus.future => (Colors.transparent, c.sub, '${d.day}', null),
              DayStatus.rest => (c.glass, c.sub, '·', null),
              DayStatus.today => (Colors.transparent, c.accent1, '${d.day}', Border.all(color: c.accent1, width: 2)),
              DayStatus.pending => (Colors.transparent, c.accent1, '!', Border.all(color: c.accent1)),
              DayStatus.missed => (const Color(0xFFFF6B6B), Colors.white, '✕', null),
            };
            return Column(children: [
              Text(labels[i], style: TextStyle(fontSize: 11, color: c.sub)),
              const SizedBox(height: 6),
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: border),
                child: Text(icon, style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ]);
          }),
      ]),
      if (streak.pendingDay != null) ...[
        const SizedBox(height: 12),
        Text(
          "Tu n'as pas fait ta séance de ${dayNames[weekday0(streak.pendingDay!)].toLowerCase()}. Rattrape-la avant minuit pour garder ta série.",
          style: TextStyle(fontSize: 12, color: c.sub),
        ),
      ],
    ]);
  }
}

class _GoalCard extends StatelessWidget {
  final AppStore store;
  const _GoalCard({required this.store});
  @override
  Widget build(BuildContext context) {
    final c = context.toji;
    final slots = store.settings.goalSlots;
    final idx = store.settings.homeGoal.clamp(0, 2);
    final g = slots[idx];
    final now = DateTime.now();
    final monthName = DateFormat.MMMM('fr_FR').format(now);
    String label, value, sub;
    double pct = 0;
    String pctText = '';
    if (g == null || g.ex.isEmpty || g.target <= 0) {
      label = 'Objectif du mois';
      value = 'Fixe ton objectif';
      sub = 'Touche ici pour choisir un exercice et un nombre';
    } else if (g.month != monthKey(now)) {
      label = 'Nouvel objectif';
      value = 'Renouvelle-le pour $monthName';
      sub = 'Précédent : ${g.target} avec ${goalLabel(g.ex)}';
    } else {
      final total = goalProgress(g, store.sessions);
      pct = total / g.target;
      pctText = '${(pct * 100).round()}%';
      label = 'Objectif · $monthName';
      value = '$total / ${g.target}${goalIsTimed(g.ex) ? ' s' : ' reps'}';
      sub = goalLabel(g.ex);
    }
    return Glass(
      child: Row(children: [
        SizedBox(width: 74, height: 74, child: CustomPaint(painter: RingPainter(pct, c.accent1, stroke: 8), child: Center(child: Text(pctText, style: const TextStyle(fontWeight: FontWeight.w700))))),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 12, color: c.sub)),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text(sub, style: TextStyle(fontSize: 12, color: c.sub)),
          ]),
        ),
      ]),
    );
  }
}
