import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:toji/data/sharing.dart';
import 'package:toji/data/store.dart';
import 'package:toji/widgets/share_sheet.dart';

void main() {
  test('lien de partage : lien complet ou code seul', () {
    const t = '0123456789abcdef0123456789abcdef';
    expect(tokenFromInput(shareUrl(t)), t);
    expect(tokenFromInput('  $t '), t);
    expect(tokenFromInput('bonjour'), isNull);
    expect(shareUrl(t), contains('?share=$t'));
  });

  test('une séance reçue est copiée dans mes séances', () async {
    SharedPreferences.setMockInitialValues({});
    final store = AppStore(await SharedPreferences.getInstance(), cloud: false);
    final item = SharedItem.fromRow({
      'id': 'x',
      'name': 'Bras de Paul',
      'from_name': 'Paul',
      'template': {
        'name': 'Bras de Paul',
        'ex': [
          {'n': 'Curl biceps', 'range': '10–12', 'sets': 3}
        ]
      },
    });
    expect(item.exerciseCount, 1);
    addSharedToProgram(store, item);
    final t = store.program.templates.values.firstWhere((t) => t.name == 'Bras de Paul');
    expect(t.ex.single.n, 'Curl biceps');
  });
}
