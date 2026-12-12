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

/// Réglages : ouverts depuis l'icône profil, en haut à droite
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final st = store.settings;
    final c = context.toji;
    Widget card(String title, List<Widget> children) => Glass(
          margin: const EdgeInsets.only(bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...children,
          ]),
        );
    return Container(
      color: c.bg1,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Réglages')),
        body: ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 32), children: [
          card('Compte', [
            Text(store.username, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(store.user?.email ?? '', style: TextStyle(color: c.sub, fontSize: 13)),
            const SizedBox(height: 10),
            GhostButton('Se déconnecter', danger: true, onPressed: () async {
              if (await confirmDialog(context, 'Se déconnecter ? Tes données restent dans ton compte.', yes: 'Se déconnecter')) {
                if (context.mounted) {
                  context.read<ActiveSession>().cancel();
                  Navigator.of(context).popUntil((r) => r.isFirst);
                }
                await store.logout();
              }
            }),
          ]),
          card('Apparence', [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mode clair'),
              value: st.light,
              onChanged: (v) => store.updateSettings((s) => s.light = v),
            ),
            const SizedBox(height: 4),
            Wrap(spacing: 10, runSpacing: 12, children: [for (final p in palettes) _paletteChip(context, store, st, p)]),
            const SectionTitle('Photo de fond'),
            Row(children: [
              Expanded(child: GhostButton(store.backgroundPath == null ? 'Choisir une photo' : 'Changer', onPressed: () => pickBackground(store))),
              if (store.backgroundPath != null) ...[
                const SizedBox(width: 8),
                Expanded(child: GhostButton('Retirer', onPressed: () => store.setBackground(null))),
              ],
            ]),
          ]),
          card('Entraînement', [
            const SectionTitle('Mon lieu et mon matériel'),
            EquipmentPicker(
              place: Equipment.of(st).place,
              items: Equipment.of(st).items,
              onChanged: (p, i) => store.updateSettings((s) {
                s.raw['place'] = p;
                s.raw['equipment'] = i.toList();
              }),
            ),
            const SectionTitle('Repos entre les séries (secondes)'),
            TextFormField(
              initialValue: '${st.restSeconds}',
              keyboardType: TextInputType.number,
              onChanged: (v) => store.updateSettings((s) => s.restSeconds = int.tryParse(v) ?? 60),
            ),
          ]),
          card('Rappels', const [_RemindersSection()]),
          card('Mes données', [
            Text('Tout est enregistré dans ton compte. La sauvegarde sert à garder une copie sur ton téléphone.', style: TextStyle(color: c.sub, fontSize: 13)),
            const SizedBox(height: 10),
            GhostButton('Exporter mes données', onPressed: () => exportBackup(context, store)),
            const SizedBox(height: 8),
            GhostButton('Importer une sauvegarde', onPressed: () => importBackup(context, store)),
            const SizedBox(height: 8),
            GhostButton("Effacer tout l'historique", danger: true, onPressed: () async {
              if (await confirmDialog(context, 'Effacer toutes tes séances, sur ce téléphone et dans ton compte ? Pense à exporter avant.', yes: 'Tout effacer')) {
                await store.resetHistory();
                if (context.mounted) showToast(context, 'Historique effacé.');
              }
            }),
          ]),
        ]),
      ),
    );
  }
}

/// Un thème : pastille de sa couleur d'accent sur son fond, et son nom
Widget _paletteChip(BuildContext context, AppStore store, AppSettings st, Palette p) {
  final c = context.toji;
  final on = st.palette == p.id || (p == palettes.first && !palettes.any((x) => x.id == st.palette));
  final v = p.swatches(st.light);
  return GestureDetector(
    onTap: () => store.updateSettings((s) => s.palette = p.id),
    child: SizedBox(
      width: 62,
      child: Column(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color(0xFF000000 | v[0]),
            border: Border.all(color: on ? c.accent1 : c.glassBorder, width: on ? 3 : 1),
          ),
          alignment: Alignment.center,
          child: Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0xFF000000 | v[2]))),
        ),
        const SizedBox(height: 4),
        Text(p.name, style: TextStyle(fontSize: 11, color: on ? c.text : c.sub, fontWeight: on ? FontWeight.w700 : FontWeight.normal)),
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
