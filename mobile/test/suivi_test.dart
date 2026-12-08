import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toji/data/defaults.dart';
import 'package:toji/data/store.dart';
import 'package:toji/logic/stats.dart';
import 'package:toji/models.dart';
import 'package:toji/screens/goals_screen.dart';
import 'package:toji/screens/report_screen.dart';
import 'package:toji/theme.dart';
import 'package:toji/widgets/calendar_dialog.dart';

Session s(DateTime d, String ex, List<int?> v) =>
    Session(id: '$d$ex', date: d, day: weekday0(d), dayName: 'X', entries: [Entry(name: ex, values: v)]);

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  test('rapport semaine : faites, manquées, total et progression', () {
    final prog = defaultProgram(); // lundi, mardi, jeudi, samedi = séances
    final now = DateTime(2026, 12, 10, 15); // jeudi
    final sessions = [
      s(DateTime(2026, 12, 1, 18), 'Gainage', [30, 40]), // mardi semaine d'avant
      s(DateTime(2026, 12, 7, 18), 'Gainage', [45, 50]), // lundi
    ];
    final r = reportFor(sessions, prog, month: false, stat: 'fam:gainage', now: now);
    expect(r.done, 1);
    expect(r.missed, 1); // mardi 8 manqué, jeudi = aujourd'hui ne compte pas
    expect(r.total, 95);
    expect(r.rows.single.cur, 50);
    expect(r.rows.single.prev, 40);
  });

  testWidgets('objectifs et calendrier s\'affichent', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
    store.settings.goalSlots = [GoalSlot(ex: 'fam:pompes', target: 100, month: monthKey(DateTime.now())), null, null];
    store.sessions = [s(DateTime.now(), 'Pompes classiques', [20, 15])];
    tester.view.physicalSize = const Size(900, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(theme: buildTheme(light: false, paletteId: 'principale'), home: const Scaffold(body: GoalsScreen())),
    ));
    expect(find.text('35 / 100'), findsOneWidget);
    expect(find.text('Il te reste 65 reps'), findsOneWidget);
    expect(find.text('Pas encore réglée'), findsNWidgets(2));
    showStreakCalendar(tester.element(find.byType(GoalsScreen)));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 faites'), findsOneWidget);
  });
}
