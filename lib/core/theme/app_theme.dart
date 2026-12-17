import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Token warna resmi PraFind mengacu pada logo maskot berang-berang detektif.
/// Konstanta lama tetap dipertahankan agar seluruh halaman eksisting kompatibel.
abstract final class PraFindColors {
  // Brand utama (Pra = hijau hutan, find = kuning amber, backing = krem hangat)
  static const ink = Color(0xFF122B1F);
  static const blue = Color(0xFF0E5A36);
  static const blueDark = Color(0xFF083D24);
  static const amber = Color(0xFFF5A623);
  static const amberDark = Color(0xFFC47A08);
  static const amberSoft = Color(0xFFFFF1D6);
  static const canvas = Color(0xFFFCF8EC);
  static const canvasSoft = Color(0xFFF4EFE0);
  static const surface = Color(0xFFFFFFFF);
  static const muted = Color(0xFF5D6F64);
  static const border = Color(0xFFE4DBC6);
  static const green = Color(0xFF15804D);
  static const greenSoft = Color(0xFFE1F2E9);
  static const red = Color(0xFFD94B43);
  static const redSoft = Color(0xFFFDE8E6);
  static const otterBrown = Color(0xFFA8724B);

  // Palet mode gelap (Deep Forest Pine)
  static const darkCanvas = Color(0xFF0B1712);
  static const darkSurface = Color(0xFF13261D);
  static const darkSurfaceElevated = Color(0xFF1A3327);
  static const darkBorder = Color(0xFF284738);
  static const darkInk = Color(0xFFF4EFE2);
  static const darkMuted = Color(0xFF9BB2A5);
  static const darkPrimary = Color(0xFF3FB97D);
  static const darkPrimaryContainer = Color(0xFF1A4331);
  static const darkOnPrimaryContainer = Color(0xFFD1F2DF);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvasOf(BuildContext context) =>
      isDark(context) ? darkCanvas : canvas;

  static Color surfaceOf(BuildContext context) =>
      isDark(context) ? darkSurface : surface;

  static Color surfaceSoftOf(BuildContext context) =>
      isDark(context) ? darkSurfaceElevated : canvasSoft;

  static Color inkOf(BuildContext context) => isDark(context) ? darkInk : ink;

  static Color mutedOf(BuildContext context) =>
      isDark(context) ? darkMuted : muted;

  static Color borderOf(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color primaryOf(BuildContext context) =>
      isDark(context) ? darkPrimary : blue;

  static Color primaryContainerOf(BuildContext context) =>
      isDark(context) ? darkPrimaryContainer : greenSoft;

  static Color amberTintOf(BuildContext context) =>
      isDark(context) ? amber.withValues(alpha: 0.16) : amberSoft;

  static Color greenTintOf(BuildContext context) =>
      isDark(context) ? darkPrimary.withValues(alpha: 0.16) : greenSoft;

  static Color redTintOf(BuildContext context) => isDark(context)
      ? const Color(0xFFFF7A72).withValues(alpha: 0.16)
      : redSoft;
}

/// Pengontrol Mode Terang/Gelap ringan tanpa bergantung pada ProviderScope,
/// sehingga aman dipakai dari widget test maupun halaman pengaturan Akun.
class PraFindThemeController {
  static const _prefKey = 'prafind_theme_mode_v1';
  static final ValueNotifier<ThemeMode> mode = ValueNotifier<ThemeMode>(
    ThemeMode.light,
  );

  static bool get isDark => mode.value == ThemeMode.dark;

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved == 'dark') {
        mode.value = ThemeMode.dark;
      } else if (saved == 'light') {
        mode.value = ThemeMode.light;
      }
    } catch (_) {
      // Abaikan bila SharedPreferences belum diinisialisasi di lingkungan tes.
    }
  }

  static Future<void> setDark(bool dark) async {
    mode.value = dark ? ThemeMode.dark : ThemeMode.light;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, dark ? 'dark' : 'light');
    } catch (_) {
      // Tetap gunakan preferensi selama sesi aktif.
    }
  }

  static Future<void> toggle() => setDark(!isDark);
}

class PraFindTheme {
  static ThemeData get light => _buildTheme(isDark: false);
  static ThemeData get dark => _buildTheme(isDark: true);

  static ThemeData _buildTheme({required bool isDark}) {
    final primary = isDark ? PraFindColors.darkPrimary : PraFindColors.blue;
    final onPrimary = isDark ? const Color(0xFF062316) : Colors.white;
    final primaryContainer = isDark
        ? PraFindColors.darkPrimaryContainer
        : PraFindColors.greenSoft;
    final onPrimaryContainer = isDark
        ? PraFindColors.darkOnPrimaryContainer
        : PraFindColors.blueDark;
    final canvas = isDark ? PraFindColors.darkCanvas : PraFindColors.canvas;
    final surface = isDark ? PraFindColors.darkSurface : PraFindColors.surface;
    final elevated = isDark
        ? PraFindColors.darkSurfaceElevated
        : PraFindColors.canvasSoft;
    final ink = isDark ? PraFindColors.darkInk : PraFindColors.ink;
    final muted = isDark ? PraFindColors.darkMuted : PraFindColors.muted;
    final border = isDark ? PraFindColors.darkBorder : PraFindColors.border;
    final error = isDark ? const Color(0xFFFF7A72) : PraFindColors.red;

    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onPrimaryContainer,
      secondary: PraFindColors.amber,
      onSecondary: const Color(0xFF231600),
      surface: surface,
      onSurface: ink,
      error: error,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      // Jika nanti ingin memakai font lokal Fredoka / Plus Jakarta Sans,
      // daftarkan file .ttf di pubspec.yaml lalu set fontFamily di sini.
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: border, width: 1.1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: border, width: 1.1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary, width: 1.7),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: error, width: 1.7),
        ),
        labelStyle: TextStyle(color: muted, fontWeight: FontWeight.w500),
        floatingLabelStyle: TextStyle(
          color: primary,
          fontWeight: FontWeight.w700,
        ),
        hintStyle: TextStyle(color: muted.withValues(alpha: 0.85)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          elevation: 0,
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          backgroundColor: surface,
          side: BorderSide(color: border),
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: PraFindColors.amber,
        foregroundColor: const Color(0xFF231600),
        elevation: 2,
        shape: const StadiumBorder(),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return primaryContainer;
            }
            return surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return onPrimaryContainer;
            }
            return ink;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: border)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primaryContainer,
        shape: const StadiumBorder(),
        side: BorderSide(color: border),
        labelStyle: TextStyle(
          color: ink,
          fontWeight: FontWeight.w600,
          fontSize: 12.5,
        ),
        secondaryLabelStyle: TextStyle(
          color: onPrimaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: border,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? elevated : PraFindColors.ink,
        contentTextStyle: TextStyle(
          color: isDark ? PraFindColors.darkInk : Colors.white,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: isDark ? BorderSide(color: border) : BorderSide.none,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return muted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return elevated;
        }),
        trackOutlineColor: WidgetStatePropertyAll(border),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: primary,
        textColor: ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        height: 68,
        indicatorColor: primary.withValues(alpha: isDark ? 0.22 : 0.14),
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected
                ? (isDark ? PraFindColors.darkPrimary : PraFindColors.blueDark)
                : muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? (isDark ? PraFindColors.darkPrimary : PraFindColors.blueDark)
                : muted,
          );
        }),
      ),
      textTheme: TextTheme(
        displaySmall: TextStyle(
          color: ink,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          height: 1.15,
        ),
        headlineMedium: TextStyle(
          color: ink,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.45,
          height: 1.18,
        ),
        titleLarge: TextStyle(
          color: ink,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          height: 1.22,
        ),
        titleMedium: TextStyle(
          color: ink,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.15,
        ),
        titleSmall: TextStyle(color: ink, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: ink, height: 1.45),
        bodyMedium: TextStyle(color: ink, height: 1.42),
        bodySmall: TextStyle(color: muted, height: 1.35),
        labelLarge: TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}
