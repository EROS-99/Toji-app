import 'package:flutter_test/flutter_test.dart';
import 'package:toji/data/defaults.dart';
import 'package:toji/logic/stats.dart';
import 'package:toji/models.dart';

void main() {
  test('résumé : reps, secondes et record', () {
    final day = DayTemplate(name: 'Test', ex: [Exercise(n: 'Pompes', sets: 2), Exercise(n: 'Gainage', sets: 1, timed: true)]);
    final prev = [
      Session(id: 'a', date: DateTime(2026, 1, 1), day: 4, dayName: 'Test', entries: [Entry(name: 'Pompes', values: [10, 10])]),
    ];
    final s = buildSummary(day, [Entry(name: 'Pompes', values: [12, 10]), Entry(name: 'Gainage', values: [45])], prev, 20);
    expect(s['reps'], 22);
    expect(s['secs'], 45);
    expect(s['series'], 3);
    expect((s['records'] as List).single, 'Pompes · 22 reps');
  });

  test('série : un jour de repos ne casse pas la série', () {
    final prog = defaultProgram();
    final today = dayOnly(DateTime.now());
    final sessions = [Session(id: 'x', date: today, day: weekday0(today), dayName: 'X', entries: [Entry(name: 'Squats', values: [10])])];
    expect(computeStreak(sessions, prog).streak, greaterThanOrEqualTo(1));
  });

  test('JSON compatible avec la version web', () {
    final j = {'id': '1', 'date': '2026-12-08T10:00:00.000Z', 'day': 2, 'dayName': 'Jambes', 'entries': [{'name': 'Squats', 'values': [12, null]}]};
    final s = Session.fromJson(j);
    expect(s.entries.first.values, [12, null]);
    expect(s.toRow()['day_name'], 'Jambes');
  });
}
