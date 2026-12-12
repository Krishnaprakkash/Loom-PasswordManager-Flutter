import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colors, type and component styles. Every text/background pair here meets
/// 4.5:1; re-check with a contrast tool before changing one.
class AppTheme {
  static const darkBg = Color(0xFF000000);
  static const darkCard = Color(0xFF2A2A2E);
  static const darkFieldBg = Color(0xFF3A3A3F);
  static const darkSecondaryLabel = Color(0xFFB0B0B5);
  static const darkError = Color(0xFFFF6B6B);

  static const lightBg = Color(0xFFF4F4F2);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightFieldBg = Color(0xFFE4E4E0);
  static const lightSecondaryLabel = Color(0xFF6B6B6B);
  static const lightFieldLabel = Color(0xFF5E5E5A);
  static const lightError = Color(0xFFC62828);

  /// Brand fill, always with black on top. Too pale for text on light.
  static const accentTeal = Color(0xFF4FC3C7);

  /// The accent for text, icons and focus rings on light surfaces.
  static const accentTealText = Color(0xFF0B6E72);

  static TextTheme _withLetterSpacing(TextTheme base, double spacing) {
    TextStyle? add(TextStyle? style) => style?.copyWith(letterSpacing: spacing);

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

  static ThemeData get dark => _build(
        const ColorScheme.dark(
          primary: accentTeal,
          onPrimary: Colors.black,
          secondary: accentTeal,
          onSecondary: Colors.black,
          error: darkError,
          onError: Colors.black,
          surface: darkCard,
          onSurface: Colors.white,
          onSurfaceVariant: darkSecondaryLabel,
        ),
        background: darkBg,
        fieldBg: darkFieldBg,
        fieldLabel: darkSecondaryLabel,
        icon: Colors.white70,
        baseText: ThemeData.dark().textTheme,
        letterSpacing: 1,
      );

  static ThemeData get light => _build(
        const ColorScheme.light(
          primary: accentTealText,
          onPrimary: Colors.white,
          secondary: accentTealText,
          onSecondary: Colors.white,
          error: lightError,
          onError: Colors.white,
          surface: lightCard,
          onSurface: Colors.black,
          onSurfaceVariant: lightSecondaryLabel,
        ),
        background: lightBg,
        fieldBg: lightFieldBg,
        fieldLabel: lightFieldLabel,
        icon: Colors.black54,
        baseText: ThemeData.light().textTheme,
        letterSpacing: 0.5,
      );

  static ThemeData _build(
    ColorScheme scheme, {
    required Color background,
    required Color fieldBg,
    required Color fieldLabel,
    required Color icon,
    required TextTheme baseText,
    required double letterSpacing,
  }) {
    RoundedRectangleBorder pill() =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));

    // Underline borders keep a floating label inside the filled field.
    UnderlineInputBorder field([BorderSide side = BorderSide.none]) =>
        UnderlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: side,
        );

    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      cardColor: scheme.surface,
      primaryColor: accentTeal,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
      ),
      textTheme: _withLetterSpacing(
        GoogleFonts.ibmPlexMonoTextTheme(baseText),
        letterSpacing,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldBg,
        border: field(),
        enabledBorder: field(),
        focusedBorder: field(BorderSide(color: scheme.primary, width: 2)),
        labelStyle: TextStyle(color: fieldLabel),
        floatingLabelStyle: TextStyle(color: fieldLabel),
        hintStyle: TextStyle(color: fieldLabel),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
      iconTheme: IconThemeData(color: icon),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accentTeal,
          foregroundColor: Colors.black,
          minimumSize: const Size(88, 48),
          shape: pill(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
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

  static TextStyle logoStyleSmall(BuildContext context) =>
      GoogleFonts.silkscreen(
        fontSize: 30,
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white
            : Colors.black,
        letterSpacing: 2,
      );

  /// The large wordmark. Shrinks only if it would not fit the screen.
  static Widget logo(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('Loom', style: logoStyle(context)),
      );

  static Color cardColor(BuildContext context) =>
      Theme.of(context).colorScheme.surface;

  static Color fieldBg(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkFieldBg
          : lightFieldBg;
}
