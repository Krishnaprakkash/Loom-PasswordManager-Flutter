import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const darkBg = Color(0xFF000000);
  static const darkCard = Color(0xFF2A2A2E);
  static const darkFieldBg = Color(0xFF3A3A3F);
  static const accentTeal = Color(0xFF4FC3C7);
  static const accentRed = Color(0xFFE5484D);

  static ThemeData get dark {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: darkBg,
      cardColor: darkCard,
      primaryColor: accentTeal,
      colorScheme: const ColorScheme.dark(
        primary: accentTeal,
        secondary: accentTeal,
        error: accentRed,
        surface: darkCard,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: darkBg,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      tooltipTheme: const TooltipThemeData(
        decoration: BoxDecoration(color: Colors.transparent),
        textStyle: TextStyle(color: Colors.transparent, fontSize: 0),
        constraints: BoxConstraints(maxHeight: 0, maxWidth: 0),
        waitDuration: Duration(days: 365),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkFieldBg,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(30),
          borderSide: BorderSide.none,
        ),
        hintStyle: const TextStyle(color: Colors.grey),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      textTheme: GoogleFonts.robotoTextTheme(ThemeData.dark().textTheme),
      iconTheme: const IconThemeData(color: Colors.white70),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentTeal,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  static ThemeData get light {
    return ThemeData(
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accentTeal,
        brightness: Brightness.light,
      ),
      textTheme: GoogleFonts.robotoTextTheme(ThemeData.light().textTheme),
    );
  }

  static TextStyle get logoStyle => GoogleFonts.silkscreen(
      fontSize: 40,
      color: Colors.white,
      letterSpacing: 2,
    );

  static TextStyle get logoStyleSmall => GoogleFonts.silkscreen(
      fontSize: 20,
      color: Colors.white,
      letterSpacing: 1,
    );
}