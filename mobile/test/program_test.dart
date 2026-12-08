import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toji/data/store.dart';
import 'package:toji/screens/program_screen.dart';
import 'package:toji/theme.dart';

void main() {
  testWidgets('programme : créer une séance et y ajouter un exercice', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs, cloud: false);
    tester.view.physicalSize = const Size(900, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(theme: buildTheme(light: false, paletteId: 'principale'), home: const ProgramScreen()),
    ));
    expect(find.text('Pompes classiques'), findsOneWidget); // séance « Pectoraux » sélectionnée par défaut

    await tester.enterText(find.widgetWithText(TextField, 'Nom (ex. Dos + Biceps)'), 'Dos + Biceps');
    await tester.tap(find.text('Créer la séance'));
    await tester.pumpAndSettle();
    expect(store.program.templates.values.any((t) => t.name == 'Dos + Biceps'), isTrue);
    expect(find.text('Aucun exercice.'), findsOneWidget);

    await tester.tap(find.text('+ Ajouter un exercice'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Ou écris le nom'), 'Curl biceps');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    final tpl = store.program.templates.values.firstWhere((t) => t.name == 'Dos + Biceps');
    expect(tpl.ex.single.n, 'Curl biceps');
    expect(prefs.getString('forge_program'), contains('Curl biceps')); // enregistré sur le téléphone
  });
}
