import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toji/data/active_session.dart';
import 'package:toji/data/store.dart';
import 'package:toji/data/catalog.dart';
import 'package:toji/data/equipment.dart';
import 'package:toji/data/onboarding.dart';
import 'package:toji/logic/stats.dart';
import 'package:toji/models.dart';

void main() {
  test('plus lourd avec moins de reps = record de force', () {
    final day = DayTemplate(name: 'Haut', ex: [Exercise(n: 'Développé couché', sets: 3, weighted: true)]);
    final before = Session(id: 'a', date: DateTime(2026, 12, 1), day: 2, dayName: 'Haut', entries: [
      Entry(name: 'Développé couché', values: [10, 10, 10], weights: [60, 60, 60]),
    ]);
    final now = [Entry(name: 'Développé couché', values: [6, 6, 5], weights: [80, 80, 80])];
    final s = buildSummary(day, now, [before], 30);
    expect(s['kg'], 1360); // 80 × 17
    expect((s['records'] as List).single, contains('80 kg × 6'));
    expect(s['reps'], 17); // moins de reps…
    expect(now.first.bestE1rm, greaterThan(before.entries.first.bestE1rm)); // …mais plus fort
  });

  test('les poids restent compatibles avec la version web', () {
    final e = Entry(name: 'Curl biceps', values: [12, null], weights: [12.5, null]);
    final j = e.toJson();
    expect(j['values'], [12, null]); // la version web ne lit que « values »
    expect(Entry.fromJson(j).weights.first, 12.5);
    expect(Entry(name: 'Pompes', values: [10]).toJson().containsKey('weights'), isFalse);
  });

  test('le catalogue suit le matériel', () {
    final pdc = const Equipment('maison', {});
    final home = const Equipment('maison', {'halteres', 'traction'});
    final gym = const Equipment('salle', {});
    CatalogExercise ex(String n) => baseCatalog.firstWhere((e) => e.n == n);
    expect(pdc.canDo(ex('Pompes classiques')), isTrue);
    expect(pdc.canDo(ex('Rowing sac à dos')), isTrue);
    expect(pdc.canDo(ex('Tractions')), isFalse);
    expect(home.canDo(ex('Tractions')), isTrue);
    expect(home.canDo(ex('Squat barre')), isFalse);
    expect(gym.canDo(ex('Presse à cuisses')), isTrue);
    expect(suggestFor('full', 'maison', {'barre'}), contains('Squat barre'));
  });

  test('séance : les kg sont enregistrés et reproposés la fois suivante', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
    final act = ActiveSession(store);
    final day = DayTemplate(name: 'Bras', ex: [Exercise(n: 'Curl biceps', sets: 2)]); // haltères → avec charge
    act.start(day);
    expect(act.loaded(0), isTrue);
    act.setWeight(0, 0, '12,5');
    act.setValue(0, 0, '10');
    act.setWeight(0, 1, '15');
    act.setValue(0, 1, '8');
    final sum = await act.finish();
    expect(store.sessions.single.entries.single.weights, [12.5, 15]);
    expect(sum!['kg'], 245); // 12,5×10 + 15×8
    act.start(day);
    expect(act.suggestedWeight(0, 1), '15');
  });
}
