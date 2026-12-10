import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/active_session.dart';
import '../data/store.dart';
import '../models.dart';
import '../theme.dart';
import '../data/defaults.dart';
import '../data/equipment.dart';
import '../data/reminders.dart';
import '../widgets/backup.dart';
import '../widgets/equipment_picker.dart';
import '../widgets/glass.dart';
import '../widgets/share_sheet.dart';
import 'goals_screen.dart';
import 'program_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final st = store.settings;
    final c = context.toji;
    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 24), children: [
      Glass(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Réglages', style: Theme.of(context).textTheme.titleLarge),
          const SectionTitle("Nom de l'app"),
          TextFormField(
            initialValue: st.raw['appName'] as String? ?? 'TOJI',
            onChanged: (v) => store.updateSettings((s) => s.appName = v.trim()),
          ),
          const SectionTitle('Apparence'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Thème clair'),
            value: st.light,
            onChanged: (v) => store.updateSettings((s) => s.light = v),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 8),
            child: Text('Thèmes TOJI', style: TextStyle(fontSize: 12, color: c.sub)),
          ),
          for (final p in tojiPalettes) _paletteTile(context, store, st, p),
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 8),
            child: Text("Thèmes de l'app web", style: TextStyle(fontSize: 12, color: c.sub)),
          ),
          for (final p in webPalettes) _paletteTile(context, store, st, p),
          const SectionTitle('Photo de fond'),
          Row(children: [
            Expanded(child: GhostButton('Choisir une photo', onPressed: () => pickBackground(store))),
            if (store.backgroundPath != null) ...[
              const SizedBox(width: 8),
              Expanded(child: GhostButton('Retirer', onPressed: () => store.setBackground(null))),
            ],
          ]),
          const SectionTitle('Temps de repos entre les séries (secondes)'),
          TextFormField(
            initialValue: '${st.restSeconds}',
            keyboardType: TextInputType.number,
            onChanged: (v) => store.updateSettings((s) => s.restSeconds = int.tryParse(v) ?? 60),
          ),
          const SectionTitle('Mon lieu et mon matériel'),
          EquipmentPicker(
            place: Equipment.of(st).place,
            items: Equipment.of(st).items,
            onChanged: (p, i) => store.updateSettings((s) {
              s.raw['place'] = p;
              s.raw['equipment'] = i.toList();
            }),
          ),
          const SectionTitle('Rappels de séance'),
          const _RemindersSection(),
          const SectionTitle('Programme'),
          GhostButton('Mon programme (jours et séances)', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProgramScreen()))),
          const SectionTitle('Séances reçues'),
          const ShareInbox(),
          const SectionTitle('Objectifs'),
          GhostButton('Objectifs du mois', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoalSettingsPage()))),
          const SectionTitle('Sauvegarde'),
          GhostButton('Exporter mes données', onPressed: () => exportBackup(context, store)),
          const SizedBox(height: 8),
          GhostButton('Importer une sauvegarde', onPressed: () => importBackup(context, store)),
          const SizedBox(height: 8),
          GhostButton("Réinitialiser l'historique", danger: true, onPressed: () async {
            if (await confirmDialog(context, 'Effacer toutes tes séances, sur ce téléphone et dans ton compte ? Pense à exporter avant.', yes: 'Tout effacer')) {
              await store.resetHistory();
              if (context.mounted) showToast(context, 'Historique effacé.');
            }
          }),
          const SectionTitle('Compte'),
          Text('Connecté : ${store.username} (${store.user?.email ?? ''})', style: TextStyle(color: c.sub, fontSize: 13)),
          const SizedBox(height: 10),
          GhostButton('Resynchroniser avec mon compte', onPressed: () async {
            await store.pullFromCloud();
            if (context.mounted) showToast(context, 'Données synchronisées.');
          }),
          const SizedBox(height: 8),
          GhostButton('Se déconnecter', danger: true, onPressed: () async {
            if (await confirmDialog(context, 'Se déconnecter ? Tes données restent dans ton compte.', yes: 'Se déconnecter')) {
              if (context.mounted) context.read<ActiveSession>().cancel();
              await store.logout();
            }
          }),
        ]),
      ),
    ]);
  }
}

/// Rappels : interrupteur général, puis une heure par jour
/// Une ligne du choix de thème : nom + ses 4 couleurs
Widget _paletteTile(BuildContext context, AppStore store, AppSettings st, Palette p) {
  final c = context.toji;
  final on = st.palette == p.id;
  return InkWell(
    onTap: () => store.updateSettings((s) => s.palette = p.id),
    borderRadius: BorderRadius.circular(12),
    child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: on ? c.accent1 : c.glassBorder, width: on ? 2 : 1),
      ),
      child: Row(children: [
        Expanded(child: Text(p.name)),
        for (final h in p.swatches(st.light))
          Container(
            width: 18, height: 18, margin: const EdgeInsets.only(left: 4),
            decoration: BoxDecoration(color: Color(0xFF000000 | h), shape: BoxShape.circle, border: Border.all(color: c.glassBorder)),
          ),
      ]),
    ),
  );
}

class _RemindersSection extends StatelessWidget {
  const _RemindersSection();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final st = store.settings;
    final c = context.toji;
    final on = st.raw['notifOn'] == true;
    Map<String, dynamic> map(String k) => Map<String, dynamic>.from(st.raw[k] as Map? ?? {});
    return Column(children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Me rappeler mes séances'),
        subtitle: Text('Une notification avec une phrase de motivation, même app fermée.', style: TextStyle(fontSize: 12, color: c.sub)),
        value: on,
        onChanged: (v) async {
          if (v && !await Reminders.requestPermission()) {
            if (context.mounted) showToast(context, 'Permission refusée — active les notifications de TOJI dans les réglages du téléphone.');
            return;
          }
          store.updateSettings((s) => s.raw['notifOn'] = v);
        },
      ),
      if (on)
        for (final d in const [1, 2, 3, 4, 5, 6, 0])
          Row(children: [
            Expanded(
              child: Text(
                dayNames[d] + (store.dayProgram(d).rest ? ' (repos)' : ''),
                style: TextStyle(fontSize: 13, color: store.dayProgram(d).rest ? c.sub : c.text),
              ),
            ),
            TextButton(
              onPressed: () async {
                final cur = (map('notifTimes')['$d'] as String? ?? '19:00').split(':');
                final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: int.parse(cur[0]), minute: int.parse(cur[1])));
                if (t == null) return;
                store.updateSettings((s) => s.raw['notifTimes'] = map('notifTimes')..['$d'] = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
              },
              child: Text(map('notifTimes')['$d'] as String? ?? '19:00'),
            ),
            Switch(
              value: map('notifEnabled')['$d'] == true,
              onChanged: (v) => store.updateSettings((s) => s.raw['notifEnabled'] = map('notifEnabled')..['$d'] = v),
            ),
          ]),
    ]);
  }
}
