import 'package:flutter_test/flutter_test.dart';
import 'package:toji/data/updates.dart';

void main() {
  test('comparaison de versions', () {
    expect(isNewer('v1.1.0', '1.0.0'), isTrue);
    expect(isNewer('1.0.10', '1.0.9'), isTrue);
    expect(isNewer('v1.0.0', '1.0.0+3'), isFalse);
    expect(isNewer('0.9.9', '1.0.0'), isFalse);
  });
}
