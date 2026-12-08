import 'package:flutter_test/flutter_test.dart';
import 'package:toji/data/onboarding.dart';
import 'package:toji/logic/stats.dart';

void main() {
  test('questionnaire : séances A et B en alternance sur les jours choisis', () {
    final p = buildOnboardingProgram('full', 'inter', [1, 3, 5], ['Pompes classiques', 'Squats', 'Gainage']);
    expect(p.dayProgram(1).name, 'Tout le corps · A');
    expect(p.dayProgram(3).name, 'Tout le corps · B');
    expect(p.dayProgram(5).name, 'Tout le corps · A');
    expect(p.dayProgram(2).rest, isTrue);
    expect(p.dayProgram(1).ex.map((e) => e.n), ['Pompes classiques', 'Gainage']);
    expect(p.dayProgram(1).ex.first.sets, 4); // niveau intermédiaire
    expect(p.dayProgram(1).ex.last.timed, isTrue);
  });

  test('rattrapage par texte', () {
    final e = parseImportText('Pompes: 15,12,10\nn importe quoi\nSquats : 20 20 18');
    expect(e.length, 2);
    expect(e.first.values, [15, 12, 10]);
    expect(e.last.name, 'Squats');
    expect(e.last.total, 58);
  });
}
