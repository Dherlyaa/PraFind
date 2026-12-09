import 'package:material_ui/material_ui.dart';

abstract final class PraFindColors {
  static const ink = Color(0xFF173B2E);
  static const blue = Color(0xFF176B48);
  static const blueDark = Color(0xFF0D4A33);
  static const amber = Color(0xFFF4A623);
  static const canvas = Color(0xFFF8F6EF);
  static const muted = Color(0xFF68776D);
  static const border = Color(0xFFE6E1D4);
  static const green = Color(0xFF16845B);
  static const red = Color(0xFFD6534A);
}

class PraFindTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: PraFindColors.blue,
      primary: PraFindColors.blue,
      secondary: PraFindColors.amber,
      surface: Colors.white,
      error: PraFindColors.red,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: PraFindColors.canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: PraFindColors.canvas,
        foregroundColor: PraFindColors.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: PraFindColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 1,
        shadowColor: PraFindColors.ink.withValues(alpha: 0.06),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: PraFindColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: PraFindColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: PraFindColors.blue, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: PraFindColors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: PraFindColors.red, width: 1.6),
        ),
        labelStyle: const TextStyle(color: PraFindColors.muted),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: PraFindColors.blue,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: PraFindColors.ink,
          side: const BorderSide(color: PraFindColors.border),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: PraFindColors.amber,
        foregroundColor: PraFindColors.ink,
        elevation: 3,
        shape: StadiumBorder(),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: scheme.primaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: const BorderSide(color: PraFindColors.border),
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
      dividerTheme: const DividerThemeData(color: PraFindColors.border),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          color: PraFindColors.ink,
          fontWeight: FontWeight.w800,
        ),
        titleLarge: TextStyle(
          color: PraFindColors.ink,
          fontWeight: FontWeight.w800,
        ),
        titleMedium: TextStyle(
          color: PraFindColors.ink,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(color: PraFindColors.ink, height: 1.4),
        bodySmall: TextStyle(color: PraFindColors.muted),
      ),
    );
  }
}
