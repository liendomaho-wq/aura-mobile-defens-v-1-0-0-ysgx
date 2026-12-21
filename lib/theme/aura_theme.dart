import 'package:material_ui/material_ui.dart';

class AuraTheme {
  static const Color amoledBlack = Color(0xFF05070B);
  static const Color glassSurface = Color(0xCC0D1320);
  static const Color glassBorder = Color(0x3300F0FF);
  static const Color cyanNeon = Color(0xFF00F0FF);
  static const Color purpleNeural = Color(0xFF8B5CF6);
  static const Color textWhite = Color(0xFFF3F4F6);
  static const Color textMuted = Color(0xFF9CA3AF);
  static const Color alertCritical = Color(0xFFEF4444);
  static const Color alertWarning = Color(0xFFF59E0B);
  static const Color alertSafe = Color(0xFF10B981);

  // Alias de compatibilidad entre Sprints 1-5
  static const Color backgroundDark = amoledBlack;
  static const Color background = amoledBlack;
  static const Color amoledBackground = amoledBlack;
  static const Color cardBackground = glassSurface;
  static const Color surfaceGlass = glassSurface;
  static const Color glassCardBackground = glassSurface;
  static const Color neonCyan = cyanNeon;
  static const Color cyanCore = cyanNeon;
  static const Color neonViolet = purpleNeural;
  static const Color neonPurple = purpleNeural;
  static const Color alertRed = alertCritical;

  static const TextStyle titleStyle = TextStyle(
    color: textWhite,
    fontWeight: FontWeight.w600,
    fontSize: 18,
  );

  static const TextStyle cyberHeaderStyle = TextStyle(
    color: textWhite,
    fontWeight: FontWeight.bold,
    fontSize: 16,
    letterSpacing: 1.1,
  );

  static ThemeData get darkTheme {
    return ThemeData.dark().copyWith(
      scaffoldBackgroundColor: amoledBlack,
      colorScheme: const ColorScheme.dark(
        primary: cyanNeon,
        secondary: purpleNeural,
        surface: glassSurface,
        error: alertCritical,
      ),
      textTheme: ThemeData.dark().textTheme.copyWith(
        displayLarge: const TextStyle(
          color: textWhite,
          fontWeight: FontWeight.bold,
          fontSize: 32,
        ),
        titleLarge: const TextStyle(
          color: textWhite,
          fontWeight: FontWeight.w600,
          fontSize: 20,
        ),
        bodyMedium: const TextStyle(
          color: textMuted,
          fontSize: 14,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: amoledBlack,
        selectedItemColor: cyanNeon,
        unselectedItemColor: textMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
    );
  }

  static BoxDecoration get glassDecoration => BoxDecoration(
        color: glassSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: glassBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D00F0FF),
            blurRadius: 12,
            spreadRadius: 2,
          ),
        ],
      );

  static BoxDecoration get glassCardDecoration => glassDecoration;
}
