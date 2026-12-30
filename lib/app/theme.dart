import 'package:flutter/material.dart';

class GoRichColors {
  static const emerald = Color(0xFF08634F);
  static const emeraldBright = Color(0xFF0A9168);
  static const emeraldDeep = Color(0xFF053B32);
  static const warmBg = Color(0xFFF9F8F4);
  static const darkBg = Color(0xFF0B1C18);
  static const darkCard = Color(0xFF122923);
  static const gold = Color(0xFFF6D387);
  static const goldBtn = Color(0xFFE0AC3E);
  static const posLight = Color(0xFF087558);
  static const negLight = Color(0xFFB5382A);
  static const trfLight = Color(0xFF1D5FA7);
  static const posDark = Color(0xFF3FD19F);
  static const negDark = Color(0xFFFF8376);
  static const trfDark = Color(0xFF7AB8FF);
}

ThemeData buildGoRichTheme(bool dark) {
  final scheme = ColorScheme.fromSeed(
    seedColor: GoRichColors.emerald,
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: dark ? const Color(0xFF0B8566) : GoRichColors.emerald,
    secondary: GoRichColors.goldBtn,
    surface: dark ? GoRichColors.darkCard : Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark ? GoRichColors.darkBg : GoRichColors.warmBg,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? GoRichColors.darkCard : Colors.white,
      foregroundColor: dark ? const Color(0xFFE7F3EE) : const Color(0xFF143832),
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardTheme(
      color: dark ? GoRichColors.darkCard : Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: dark ? const Color(0xFF204037) : const Color(0xFFDFE7E1),
        ),
      ),
      margin: const EdgeInsets.symmetric(vertical: 5),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF17342C) : Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF204037) : const Color(0xFFDFE7E1),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: dark ? const Color(0xFF204037) : const Color(0xFFDFE7E1),
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dark ? const Color(0xFF0B8566) : GoRichColors.emerald,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    ),
  );
}
