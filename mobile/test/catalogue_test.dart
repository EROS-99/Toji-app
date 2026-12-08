import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toji/data/active_session.dart';
import 'package:toji/data/store.dart';
import 'package:toji/screens/catalogue_screen.dart';
import 'package:toji/theme.dart';

void main() {
  testWidgets('séance composée : 3 zones × 2 exercices puis lancement', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
    store.settings.raw['place'] = 'salle'; // tout le matériel
    final active = ActiveSession(store);
    var launched = false;
    tester.view.physicalSize = const Size(800, 20000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: store), ChangeNotifierProvider.value(value: active)],
      child: MaterialApp(
        theme: buildTheme(light: false, paletteId: 'principale'),
        home: Scaffold(body: CatalogueScreen(onLaunched: () => launched = true)),
      ),
    ));
    Future<void> add(String name) async {
      final row = find.ancestor(of: find.text(name, findRichText: true), matching: find.byType(Row)).first;
      await tester.tap(find.descendant(of: row, matching: find.text('Ajouter')));
      await tester.pump();
    }

    for (final n in ['Pompes diamant', 'Développé couché', 'Tractions', 'Superman', 'Squats', 'Hip thrust']) {
      await add(n);
    }
    expect(find.text('✓ Séance prête : 3 zones, 2 exercices par zone.'), findsOneWidget);
    await tester.tap(find.text('Lancer la séance composée'));
    await tester.pump();
    expect(launched, isTrue);
    expect(active.day!.ex.length, 6);
    expect(active.day!.name, 'Composée — Pectoraux + Dos + Jambes');
    expect(active.day!.ex.firstWhere((e) => e.n == 'Développé couché').weighted, isTrue);
  });

  testWidgets('à la maison sans matériel, les exercices à barre sont masqués', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
    store.settings.raw['place'] = 'maison';
    tester.view.physicalSize = const Size(800, 20000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider.value(value: store), ChangeNotifierProvider.value(value: ActiveSession(store))],
      child: MaterialApp(theme: buildTheme(light: false, paletteId: 'principale'), home: Scaffold(body: CatalogueScreen(onLaunched: () {}))),
    ));
    expect(find.text('Pompes diamant', findRichText: true), findsOneWidget);
    expect(find.text('Développé couché', findRichText: true), findsNothing);
    expect(find.text('Tractions', findRichText: true), findsNothing);
  });
}
