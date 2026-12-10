import 'package:material_ui/material_ui.dart';

/// Sistema visual Garantix: azul profundo, azul eléctrico, degradado
/// azul→violeta para tarjetas tipo cartera digital.
class GxColors {
  static const navy = Color(0xFF0A1230);
  static const navy2 = Color(0xFF111B45);
  static const electric = Color(0xFF2F6BFF);
  static const violet = Color(0xFF7B5CFF);
  static const ink = Color(0xFF0B0F1A);
  static const paper = Color(0xFFF5F7FC);
  static const ok = Color(0xFF1FB57A);
  static const warn = Color(0xFFF2A007);
  static const danger = Color(0xFFE5484D);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1B2C7A), electric, violet],
  );

  static const cardGradients = [
    [Color(0xFF15215C), Color(0xFF2F6BFF)],
    [Color(0xFF2A1B6E), Color(0xFF7B5CFF)],
    [Color(0xFF0E2A4F), Color(0xFF2B8CFF)],
    [Color(0xFF231F4F), Color(0xFF5B6BFF)],
  ];
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: GxColors.electric,
    brightness: b,
    primary: dark ? const Color(0xFF6D95FF) : GxColors.electric,
    secondary: GxColors.violet,
    surface: dark ? const Color(0xFF0D1226) : Colors.white,
    error: GxColors.danger,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: b,
  );
  return base.copyWith(
    scaffoldBackgroundColor: dark ? const Color(0xFF070B1A) : GxColors.paper,
    textTheme: base.textTheme.apply(
      bodyColor: dark ? Colors.white : GxColors.ink,
      displayColor: dark ? Colors.white : GxColors.ink,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: dark ? Colors.white : GxColors.ink,
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: dark ? Colors.white : GxColors.ink,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF111833) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF141C3A) : const Color(0xFFEDF1FA),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF0B1024) : Colors.white,
      indicatorColor: GxColors.electric.withValues(alpha: .15),
      labelTextStyle: WidgetStatePropertyAll(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    ),
  );
}
