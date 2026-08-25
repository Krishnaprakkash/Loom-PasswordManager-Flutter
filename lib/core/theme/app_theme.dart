import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const darkBg = Color(0xFF000000);
  static const darkCard = Color(0xFF2A2A2E);
  static const darkFieldBg = Color(0xFF3A3A3F);
  static const accentTeal = Color(0xFF4FC3C7);
  static const accentRed = Color(0xFFE5484D);

  static const lightBg = Color(0xFFF4F4F2);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightFieldBg = Color(0xFFE4E4E0);
  static const lightBorder = Color(0xFFE5E5E0);

  static TextTheme _withLetterSpacing(TextTheme base, double spacing) {
  TextStyle? add(TextStyle? style) =>
      style?.copyWith(letterSpacing: spacing);

  return base.copyWith(
    displayLarge: add(base.displayLarge),
    displayMedium: add(base.displayMedium),
    displaySmall: add(base.displaySmall),
    headlineLarge: add(base.headlineLarge),
    headlineMedium: add(base.headlineMedium),
    headlineSmall: add(base.headlineSmall),
    titleLarge: add(base.titleLarge),
    titleMedium: add(base.titleMedium),
    titleSmall: add(base.titleSmall),
    bodyLarge: add(base.bodyLarge),
    bodyMedium: add(base.bodyMedium),
    bodySmall: add(base.bodySmall),
    labelLarge: add(base.labelLarge),
    labelMedium: add(base.labelMedium),
    labelSmall: add(base.labelSmall),
  );
}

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
      textTheme: _withLetterSpacing(
        GoogleFonts.ibmPlexMonoTextTheme(ThemeData.dark().textTheme),
        1,
      ),
      iconTheme: const IconThemeData(color: Colors.white70),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentTeal,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }

  static ThemeData get light {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: lightBg,
      cardColor: lightCard,
      primaryColor: accentTeal,
      colorScheme: const ColorScheme.light(
        primary: accentTeal,
        secondary: accentTeal,
        error: accentRed,
        surface: lightCard,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: lightBg,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightFieldBg,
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
        hintStyle: TextStyle(color: Colors.grey.shade600),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      textTheme: _withLetterSpacing(
        GoogleFonts.ibmPlexMonoTextTheme(ThemeData.light().textTheme),
        0.5,
      ),
      iconTheme: const IconThemeData(color: Colors.black54),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentTeal,
          foregroundColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accentTeal,
        foregroundColor: Colors.black,
      ),
    );
  }


  static TextStyle logoStyle(BuildContext context) => GoogleFonts.silkscreen(
        fontSize: 120,
        fontWeight: FontWeight.w100,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white
            : Colors.black,
        letterSpacing: 2,
      );

  static TextStyle logoStyleSmall(BuildContext context) => GoogleFonts.silkscreen(
        fontSize: 30,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white
            : Colors.black,
        letterSpacing: 2,
      );
  static Color cardColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? darkCard : lightCard;

  static Color fieldBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkFieldBg
          : lightFieldBg;

  static Color pageBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkBg : lightBg;
}