import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toji/data/store.dart';
import 'package:toji/models.dart';

void main() {
  test('une séance supprimée hors connexion reste en attente de suppression', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs, cloud: false);
    await store.addSession(Session(id: 'a', date: DateTime(2026, 12, 1), day: 2, dayName: 'Jambes'));
    await store.deleteSession(store.sessions.single);
    expect(store.sessions, isEmpty);
    expect(prefs.getStringList('toji_pending_deletes'), ['a']);
  });

  test('import de sauvegarde sans doublons', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
    await store.addSession(Session(id: 'a', date: DateTime.utc(2026, 12, 1, 18), day: 2, dayName: 'Jambes'));
    final backup = store.exportData();
    (backup['sessions'] as List).add({'id': 'b', 'date': '2026-12-02T18:00:00.000Z', 'day': 3, 'dayName': 'Repos', 'entries': []});
    final added = await store.importData(backup);
    expect(added, 1);
    expect(store.sessions.length, 2);
  });

  test("import d'un export de la version web (sans id, sans programme)", () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
    final web = {
      'sessions': [
        {'date': '2026-11-03T17:42:11.512Z', 'day': 1, 'dayName': 'Pectoraux + Triceps + Abdos', 'entries': [{'name': 'Pompes classiques', 'values': [15, 12, null]}]},
        {'date': '2026-11-04T09:00:00.000Z', 'day': 2, 'dayName': 'Jambes', 'entries': [], 'skip': true},
      ],
      'settings': {'theme': 'light', 'palette': 'ocean', 'appName': 'TOJI', 'notifTimes': {'1': '18:30'}, 'notifEnabled': {'1': true}, 'restSeconds': 90},
    };
    expect(await store.importData(web), 2);
    expect(store.sessions.every((s) => s.id.isNotEmpty), isTrue);
    expect(store.sessions.first.entries.first.values, [15, 12, null]);
    expect(store.sessions.last.skip, isTrue);
    expect(store.settings.restSeconds, 90);
    expect(store.settings.palette, 'ocean');
    expect(store.program.templates.containsKey('t_pec'), isTrue); // programme inchangé
    expect(await store.importData(web), 0); // réimporter ne crée pas de doublons
  });
}
