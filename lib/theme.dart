// Keep the Material import compatible with stable Flutter releases.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Warm neutrals tinted toward lamplight; amber is the only accent.
class Palette {
  const Palette({
    required this.bg,
    required this.surface,
    required this.line,
    required this.ink,
    required this.inkSoft,
    required this.accent,
    required this.onAccent,
    required this.danger,
  });

  final Color bg, surface, line, ink, inkSoft, accent, onAccent, danger;

  static const light = Palette(
    bg: Color(0xFFF7F3EC),
    surface: Color(0xFFFFFCF6),
    line: Color(0xFFE3DACB),
    ink: Color(0xFF231F18),
    inkSoft: Color(0xFF6B6254),
    accent: Color(0xFFB45309),
    onAccent: Color(0xFFFFFAF0),
    danger: Color(0xFFA32A1E),
  );

  static const dark = Palette(
    bg: Color(0xFF14120F),
    surface: Color(0xFF1E1B16),
    line: Color(0xFF332E26),
    ink: Color(0xFFF3EDE2),
    inkSoft: Color(0xFFADA392),
    accent: Color(0xFFF2B24A),
    onAccent: Color(0xFF1A1305),
    danger: Color(0xFFFF8A78),
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;
}

ThemeData buildTheme(Palette p, Brightness b) {
  final base = ThemeData(brightness: b, useMaterial3: true);
  final text = GoogleFonts.instrumentSansTextTheme(base.textTheme)
      .apply(bodyColor: p.ink, displayColor: p.ink);
  return base.copyWith(
    scaffoldBackgroundColor: p.bg,
    colorScheme: ColorScheme.fromSeed(seedColor: p.accent, brightness: b).copyWith(
      primary: p.accent,
      onPrimary: p.onAccent,
      surface: p.surface,
      onSurface: p.ink,
      error: p.danger,
    ),
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall
          ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.3),
    ),
    dividerColor: p.line,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accent.withValues(alpha: 0.3),
      selectionHandleColor: p.accent,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      side: BorderSide(color: p.line),
      shape: const StadiumBorder(),
      labelStyle: text.bodyMedium,
    ),
  );
}
