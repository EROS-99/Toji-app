import 'package:flutter_test/flutter_test.dart';
import 'package:toji/data/challenges.dart';

Challenge ch(String status, {int? from, int? to, String? deadline}) => Challenge.fromRow({
      'id': 1,
      'from_user': 'moi',
      'to_user': 'ami',
      'title': 'Test',
      'format': 'total',
      'status': status,
      'exercises': [
        {'n': 'Pompes', 'desc': 'Poitrine au sol'}
      ],
      'from_score': from,
      'to_score': to,
      'deadline': deadline,
    });

void main() {
  test('rangement des défis par section', () {
    expect(sectionOf(ch('pending'), 'moi'), ChallengeSection.sent);
    expect(sectionOf(ch('pending'), 'ami'), ChallengeSection.received);
    expect(sectionOf(ch('accepted'), 'ami'), ChallengeSection.active);
    expect(sectionOf(ch('refused'), 'moi'), ChallengeSection.finished);
  });

  test('résultat et suppression', () {
    final c = ch('done', from: 50, to: 42);
    expect(resultText(c, 'moi', 'Ami'), 'Tu gagnes !');
    expect(resultText(c, 'ami', 'Moi'), 'Moi gagne.');
    expect(c.deletable, isTrue);
    expect(c.exName, 'Pompes');
    expect(ch('accepted', deadline: '2000-01-01T00:00:00Z').deletable, isTrue);
    expect(ch('accepted', deadline: '2999-01-01T00:00:00Z').deletable, isFalse);
  });
}
