import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AuraTheme {
  static const Color amoledBlack = Color(0xFF05070B);
  static const Color glassSurface = Color(0xCC0D1320);
  static const Color glassBorder = Color(0x3300F0FF);
  static const Color cyanNeon = Color(0xFF00F0FF);
  static const Color purpleNeural = Color(0xFF8B5CF6);
  static const Color textWhite = Color(0xFFF3F4F6);
  static const Color textMuted = Color(0xFF9CA3AF);
  static const Color alertCritical = Color(0xFFEF4444);
  static const Color alertWarning = Color(0xFBF59E0B);
  static const Color alertSafe = Color(0xFF10B981);

  static ThemeData get darkTheme {
    return ThemeData.dark().copyWith(
      scaffoldBackgroundColor: amoledBlack,
      colorScheme: const ColorScheme.dark(
        primary: cyanNeon,
        secondary: purpleNeural,
        surface: glassSurface,
        background: amoledBlack,
        error: alertCritical,
      ),
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
        displayLarge: const TextStyle(color: textWhite, fontWeight: FontWeight.bold, fontSize: 32),
        titleLarge: const TextStyle(color: textWhite, fontWeight: FontWeight.w600, fontSize: 20),
        bodyMedium: const TextStyle(color: textMuted, fontSize: 14),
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
        boxShadow: [
          BoxShadow(
            color: cyanNeon.withOpacity(0.05),
            blurRadius: 12,
            spreadRadius: 2,
          ),
        ],
      );
}
