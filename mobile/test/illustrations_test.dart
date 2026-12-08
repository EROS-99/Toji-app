import 'package:flutter_test/flutter_test.dart';
import 'package:toji/data/catalog.dart';
import 'package:toji/data/illustrations.dart';
import 'package:toji/data/poses.dart';

void main() {
  test('chaque exercice du catalogue a une fiche et un schéma', () {
    for (final e in baseCatalog) {
      final g = exerciseGuides[e.n] ?? moreGuides[e.n];
      expect(g, isNotNull, reason: 'pas de fiche pour ${e.n}');
      expect(poses[g!.pose] ?? morePoses[g.pose], isNotNull, reason: 'pas de schéma pour ${e.n}');
      expect(g.tips.length, greaterThan(40), reason: 'conseil trop court pour ${e.n}');
    }
  });
}
