import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class Palette {
  final String id, name;
  final List<int> c; // palettes de l'app web : du plus sombre au plus clair
  /// Thèmes propres à l'app mobile : [fond, fond 2, accent, accent 2] pour le mode sombre et le mode clair
  final List<int>? dark, light;
  const Palette(this.id, this.name, this.c) : dark = null, light = null;
  const Palette.tuned(this.id, this.name, {required List<int> this.dark, required List<int> this.light}) : c = dark;
  bool get tuned => dark != null;

  /// Les 4 pastilles affichées dans le choix du thème
  List<int> swatches(bool isLight) => tuned ? (isLight ? light! : dark!) : c;
}

/// Thèmes de l'app mobile : couleurs simples, contrastes vérifiés en sombre et en clair.
const tojiPalettes = [
  Palette.tuned('t_nuit', 'Nuit (TOJI d\'origine)',
      dark: [0x0B0E17, 0x151A2B, 0x22D3EE, 0x2563EB], light: [0xEEF1F8, 0xDFE6F5, 0x0E7490, 0x2563EB]),
  Palette.tuned('t_braise', 'Braise',
      dark: [0x15100D, 0x2A1C15, 0xFF7A30, 0xFFB347], light: [0xFFF5EE, 0xFBE3D3, 0xC2410C, 0xEA580C]),
  Palette.tuned('t_volt', 'Volt',
      dark: [0x0E100B, 0x1B2014, 0xC6F432, 0x84CC16], light: [0xF5F9EC, 0xE4EFCF, 0x4D7C0F, 0x65A30D]),
  Palette.tuned('t_foret', 'Forêt',
      dark: [0x0A1411, 0x13241E, 0x34D399, 0xA7F3D0], light: [0xEEF8F3, 0xD8EEE3, 0x047857, 0x059669]),
  Palette.tuned('t_rubis', 'Rubis',
      dark: [0x140B0E, 0x26131A, 0xFB7185, 0xF43F5E], light: [0xFFF1F3, 0xFBDDE3, 0xBE123C, 0xE11D48]),
  Palette.tuned('t_or', 'Or',
      dark: [0x12100A, 0x221D10, 0xF5C542, 0xFDE68A], light: [0xFBF7EA, 0xF1E7C6, 0x92400E, 0xB45309]),
  Palette.tuned('t_graphite', 'Graphite',
      dark: [0x111214, 0x1E2024, 0xE5E7EB, 0x9CA3AF], light: [0xF4F4F5, 0xE4E4E7, 0x27272A, 0x52525B]),
];

/// Thèmes de l'ancienne app (web), gardés à l'identique.
const webPalettes = [
  Palette('principale', 'Principale', [0x04125C, 0x1941BA, 0x316FF6, 0x92BDF9]),
  Palette('lavande', 'Lavande', [0xA775C9, 0xD480BB, 0xDEAFC2, 0xEAF7EC]),
  Palette('mauve', 'Mauve nuit', [0x16131F, 0x4A3F4B, 0x806C79, 0xF0D9E4]),
  Palette('bordeaux', 'Bordeaux', [0x24191A, 0x7E6667, 0xAF9197, 0xC5B5B6]),
  Palette('ocean', 'Océan', [0x001B48, 0x024578, 0x0185BE, 0x97CADB]),
  Palette('lagon', 'Lagon', [0xCCA8DB, 0xF4A07B, 0x86E3C3, 0xFFDD84]),
  Palette('corail', 'Corail', [0xE25B45, 0xADC865, 0x86D5C9, 0xFAC172]),
  Palette('peche', 'Pêche', [0xE79796, 0xC6C59C, 0xFFC98B, 0xF5CEC7]),
];

const palettes = [...tojiPalettes, ...webPalettes];

/// Couleurs propres à TOJI, accessibles partout avec la couleur du thème
class TojiColors extends ThemeExtension<TojiColors> {
  final Color bg1, bg2, accent1, accent2, text, sub, glass, glassBorder;
  /// Couleur du texte posé sur la couleur d'accent (boutons, pastilles)
  final Color onAccent;
  bool get isLightBg => bg1.computeLuminance() > 0.18;
  static const danger = Color(0xFFF87171);
  static const ok = Color(0xFF4ADE80);

  const TojiColors({required this.bg1, required this.bg2, required this.accent1, required this.accent2, required this.text, required this.sub, required this.glass, required this.glassBorder, required this.onAccent});

  @override
  TojiColors copyWith() => this;
  @override
  TojiColors lerp(ThemeExtension<TojiColors>? other, double t) => (t < 0.5 || other is! TojiColors) ? this : other;
}

extension TojiContext on BuildContext {
  TojiColors get toji => Theme.of(this).extension<TojiColors>()!;
  /// Couleur du texte posé sur la couleur d'accent
  Color get onAccent => toji.onAccent;
}

/// Couleurs d'un thème, sans les polices (testable seul)
TojiColors resolveColors({required bool light, required String paletteId}) {
  final p = palettes.firstWhere((x) => x.id == paletteId, orElse: () => webPalettes.first);
  Color col(int v) => Color(0xFF000000 | v);
  late final Color bg1, bg2, accent1, accent2;
  if (p.tuned) {
    final v = light ? p.light! : p.dark!;
    bg1 = col(v[0]); bg2 = col(v[1]); accent1 = col(v[2]); accent2 = col(v[3]);
  } else if (light) {
    bg1 = col(p.c[3]); bg2 = col(p.c[2]); accent1 = col(p.c[1]); accent2 = col(p.c[0]);
  } else {
    bg1 = col(p.c[0]); bg2 = col(p.c[1]); accent1 = col(p.c[2]); accent2 = col(p.c[3]);
  }
  // Le texte suit la clarté réelle du fond : certaines palettes web ont un fond clair même en mode sombre
  // (Lavande, Lagon, Corail, Pêche), où le texte blanc devenait illisible.
  // Texte posé sur la couleur d'accent : noir ou blanc selon ce qui se lit le mieux
  final onAccent = accent1.computeLuminance() > 0.18 ? const Color(0xFF0B0E17) : Colors.white;
  return bg1.computeLuminance() > 0.18
      ? TojiColors(bg1: bg1, bg2: bg2, accent1: accent1, accent2: accent2, text: const Color(0xFF161A26), sub: const Color(0xFF4B5166), glass: const Color(0x8CFFFFFF), glassBorder: const Color(0x2214192D), onAccent: onAccent)
      : TojiColors(bg1: bg1, bg2: bg2, accent1: accent1, accent2: accent2, text: const Color(0xFFEEF1F8), sub: const Color(0xFFA3ACC2), glass: const Color(0x0FFFFFFF), glassBorder: const Color(0x24FFFFFF), onAccent: onAccent);
}

ThemeData buildTheme({required bool light, required String paletteId}) {
  final colors = resolveColors(light: light, paletteId: paletteId);
  final lightBg = colors.isLightBg;
  final onAccent = colors.onAccent;

  final base = ThemeData(brightness: lightBg ? Brightness.light : Brightness.dark, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: colors.bg1,
    colorScheme: base.colorScheme.copyWith(primary: colors.accent1, secondary: colors.accent2, surface: colors.bg1, onPrimary: onAccent),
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
