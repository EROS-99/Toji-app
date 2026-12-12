import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toji/theme.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  test('textes lisibles sur tous les thèmes, en sombre et en clair', () {
    for (final p in palettes) {
      for (final light in [false, true]) {
        final c = resolveColors(light: light, paletteId: p.id);
        final where = '${p.id} ${light ? 'clair' : 'sombre'}';
        expect(contrast(c.text, c.bg1), greaterThan(4.5), reason: 'texte $where');
        expect(contrast(c.onAccent, c.accent1), greaterThan(4.5), reason: 'bouton $where');
        expect(contrast(c.accent1, c.bg1), greaterThan(3), reason: 'accent $where');
      }
    }
  });
  test('identifiants uniques et ancien thème web = Nuit', () {
    expect(palettes.map((p) => p.id).toSet().length, palettes.length);
    expect(resolveColors(light: false, paletteId: 'principale').bg1, const Color(0xFF0B0E17));
  });
}
