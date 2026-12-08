import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class Palette {
  final String id, name;
  final List<int> c; // du plus sombre au plus clair
  const Palette(this.id, this.name, this.c);
}

const palettes = [
  Palette('principale', 'Principale', [0x04125C, 0x1941BA, 0x316FF6, 0x92BDF9]),
  Palette('lavande', 'Lavande', [0xA775C9, 0xD480BB, 0xDEAFC2, 0xEAF7EC]),
  Palette('mauve', 'Mauve nuit', [0x16131F, 0x4A3F4B, 0x806C79, 0xF0D9E4]),
  Palette('bordeaux', 'Bordeaux', [0x24191A, 0x7E6667, 0xAF9197, 0xC5B5B6]),
  Palette('ocean', 'Océan', [0x001B48, 0x024578, 0x0185BE, 0x97CADB]),
  Palette('lagon', 'Lagon', [0xCCA8DB, 0xF4A07B, 0x86E3C3, 0xFFDD84]),
  Palette('corail', 'Corail', [0xE25B45, 0xADC865, 0x86D5C9, 0xFAC172]),
  Palette('peche', 'Pêche', [0xE79796, 0xC6C59C, 0xFFC98B, 0xF5CEC7]),
];

/// Couleurs propres à TOJI, accessibles partout avec la couleur du thème
class TojiColors extends ThemeExtension<TojiColors> {
  final Color bg1, bg2, accent1, accent2, text, sub, glass, glassBorder;
  static const danger = Color(0xFFF87171);
  static const ok = Color(0xFF4ADE80);

  const TojiColors({required this.bg1, required this.bg2, required this.accent1, required this.accent2, required this.text, required this.sub, required this.glass, required this.glassBorder});

  @override
  TojiColors copyWith() => this;
  @override
  TojiColors lerp(ThemeExtension<TojiColors>? other, double t) => (t < 0.5 || other is! TojiColors) ? this : other;
}

extension TojiContext on BuildContext {
  TojiColors get toji => Theme.of(this).extension<TojiColors>()!;
}

ThemeData buildTheme({required bool light, required String paletteId}) {
  final p = palettes.firstWhere((x) => x.id == paletteId, orElse: () => palettes.first);
  Color c(int i) => Color(0xFF000000 | p.c[i]);
  final colors = light
      ? TojiColors(bg1: c(3), bg2: c(2), accent1: c(1), accent2: c(0), text: const Color(0xFF161A26), sub: const Color(0xFF5B6178), glass: const Color(0x8CFFFFFF), glassBorder: const Color(0x1A14192D))
      : TojiColors(bg1: c(0), bg2: c(1), accent1: c(2), accent2: c(3), text: const Color(0xFFEEF1F8), sub: const Color(0xFF9AA3BA), glass: const Color(0x0FFFFFFF), glassBorder: const Color(0x24FFFFFF));
  final base = ThemeData(brightness: light ? Brightness.light : Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: colors.bg1,
    colorScheme: base.colorScheme.copyWith(primary: colors.accent1, secondary: colors.accent2, surface: colors.bg1, onPrimary: const Color(0xFF0B0E17)),
    textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(bodyColor: colors.text, displayColor: colors.text).copyWith(
          headlineSmall: GoogleFonts.spaceGrotesk(fontSize: 26, fontWeight: FontWeight.w700, color: colors.text),
          titleLarge: GoogleFonts.spaceGrotesk(fontSize: 22, fontWeight: FontWeight.w700, color: colors.text),
        ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.glass,
      isDense: true,
      hintStyle: TextStyle(color: colors.sub),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: colors.glassBorder)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: colors.glassBorder)),
    ),
    dialogTheme: DialogTheme(backgroundColor: colors.bg2, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22))),
    extensions: [colors],
  );
}
