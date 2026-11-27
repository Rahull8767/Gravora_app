import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class GravoraTheme {
  // Brand Color Palette
  static const Color warmIvory = Color(0xFFF7F3EB);
  static const Color walnutBrown = Color(0xFF754416);
  static const Color charcoal = Color(0xFF29241F);
  static const Color mutedBrass = Color(0xFFB58A4A);

  // Surface & Accent Tones
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color cardBg = Color(0xFFFAF7F2);
  static const Color borderBeige = Color(0xFFE5DDD0);
  static const Color textMuted = Color(0xFF7D756C);
  static const Color laserCutRed = Color(0xFFD93829);
  static const Color engraveBlue = Color(0xFF2D68C4);
  static const Color validGreen = Color(0xFF2E7D32);
  static const Color warningAmber = Color(0xFFD97706);

  static ThemeData get theme {
    final textTheme = TextTheme(
      displayLarge: GoogleFonts.cormorantGaramond(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        color: walnutBrown,
        letterSpacing: 1.5,
      ),
      displayMedium: GoogleFonts.cormorantGaramond(
        fontSize: 26,
        fontWeight: FontWeight.w600,
        color: charcoal,
        letterSpacing: 1.0,
      ),
      headlineMedium: GoogleFonts.cormorantGaramond(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: walnutBrown,
        letterSpacing: 0.8,
      ),
      titleLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: charcoal,
      ),
      titleMedium: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: charcoal,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: charcoal,
        height: 1.5,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: textMuted,
        height: 1.4,
      ),
      labelLarge: GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: walnutBrown,
        letterSpacing: 0.5,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: warmIvory,
      colorScheme: ColorScheme.light(
        primary: walnutBrown,
        secondary: mutedBrass,
        surface: surfaceWhite,
        error: laserCutRed,
        onPrimary: surfaceWhite,
        onSurface: charcoal,
      ),
      textTheme: textTheme,
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: borderBeige, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: borderBeige,
        thickness: 1,
        space: 24,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: walnutBrown,
          foregroundColor: surfaceWhite,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: walnutBrown,
          side: const BorderSide(color: walnutBrown, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceWhite,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: borderBeige, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: borderBeige, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: walnutBrown, width: 1.5),
        ),
        hintStyle: GoogleFonts.inter(
          fontSize: 13,
          color: textMuted.withOpacity(0.6),
        ),
      ),
    );
  }
}

