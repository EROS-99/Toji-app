import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toji/data/active_session.dart';
import 'package:toji/data/store.dart';
import 'package:toji/screens/home_screen.dart';
import 'package:toji/screens/settings_screen.dart';
import 'package:toji/theme.dart';

Future<(AppStore, ActiveSession)> _pump(WidgetTester tester, Widget home) async {
  await initializeDateFormatting('fr_FR');
  SharedPreferences.setMockInitialValues({});
  final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
  store.settings.raw['place'] = 'salle';
  final active = ActiveSession(store);
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [ChangeNotifierProvider.value(value: store), ChangeNotifierProvider.value(value: active)],
    child: MaterialApp(theme: buildTheme(light: false, paletteId: 't_nuit'), home: Scaffold(body: home)),
  ));
  return (store, active);
}

void main() {
  testWidgets('accueil : actions rares dans « Autre chose… », reprise de la séance en cours', (tester) async {
    var opened = 0;
    final (store, active) = await _pump(tester, HomeScreen(openSession: () => opened++));
    await tester.tap(find.text('Autre chose…'));
    await tester.pumpAndSettle();
    expect(find.text('Séance libre'), findsOneWidget);
    expect(find.text('Rattraper une séance passée'), findsOneWidget);
    Navigator.of(tester.element(find.text('Séance libre'))).pop();
    await tester.pumpAndSettle();

    final tpl = store.program.templates.values.firstWhere((t) => !t.rest && t.ex.isNotEmpty);
    active.start(tpl);
    await tester.pump();
    expect(find.text('Séance en cours'), findsOneWidget);
    expect(find.text('Commencer la séance'), findsNothing);
    await tester.tap(find.text('Reprendre la séance'));
    expect(opened, 1);
  });

  testWidgets('réglages : 7 thèmes TOJI, plus de nom d’app ni de thèmes web', (tester) async {
    await _pump(tester, const SettingsScreen());
    for (final p in palettes) {
      expect(find.text(p.name), findsOneWidget);
    }
    expect(find.text('Lavande'), findsNothing);
    expect(find.textContaining("Nom de l'app"), findsNothing);
    expect(find.text('Se déconnecter'), findsOneWidget);
  });
}
