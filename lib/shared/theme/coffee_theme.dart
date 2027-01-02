import 'package:flutter/material.dart';

/// Brand colors from the Coffee mockups (dark is the mockups' native mode).
class CoffeeColors {
  static const espressoGround = Color(0xFF1B0E06);
  static const mediumRoast = Color(0xFF311E1A);
  static const roastElevated = Color(0xFF3D2621);
  static const roastedCoffee = Color(0xFF5F3720);
  static const amberSteam = Color(0xFFF0A840);
  static const amberGlow = Color(0xFFFAC575);
  static const espressoGoldPill = Color(0xFF2B1B0D);
  static const creamFoam = Color(0xFFFAF0E2);
  static const latteBeige = Color(0xFFC7B5A5);
  static const toastedOat = Color(0xFFB8A28F);
  static const warmTaupe = Color(0xFF6B5A52);
  static const caramelBorder = Color(0xFFA68878);
}

/// Corner radii: 12 for cards and pills, 8 for compact controls.
class CoffeeRadii {
  static const double compact = 8;
  static const double card = 12;
  static const double large = 16;
}

/// Spacing scale (4px base, as in the mockups).
class CoffeeSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 20; // mobile page padding
  static const double xl = 24;
  static const double xxl = 32; // desktop page padding
}

/// Builds every TextTheme in this file.
///
/// Both families default to null, meaning a serif fallback for headlines and
/// the platform default for body text. To use the real fonts later, pass
/// `GoogleFonts.cormorantGaramond().fontFamily` and
/// `GoogleFonts.inter().fontFamily` in [_textTheme] below (the only call
/// site). Nothing else in this file needs to change.
TextTheme _coffeeTextTheme(
  TextTheme base, {
  String? headlineFamily,
  String? bodyFamily,
}) {
  TextStyle? headline(TextStyle? s, FontWeight weight) => s?.copyWith(
        fontFamily: headlineFamily,
        fontFamilyFallback:
            headlineFamily == null ? const ['Georgia', 'Cambria', 'serif'] : null,
        fontWeight: weight,
      );
  TextStyle? body(TextStyle? s, [FontWeight? weight]) =>
      s?.copyWith(fontFamily: bodyFamily, fontWeight: weight);

  return base.copyWith(
    displayLarge: headline(base.displayLarge, FontWeight.w700),
    displayMedium: headline(base.displayMedium, FontWeight.w700),
    displaySmall: headline(base.displaySmall, FontWeight.w700),
    headlineLarge: headline(base.headlineLarge, FontWeight.w700),
    headlineMedium: headline(base.headlineMedium, FontWeight.w700),
    headlineSmall: headline(base.headlineSmall, FontWeight.w600),
    titleLarge: headline(base.titleLarge, FontWeight.w600),
    titleMedium: body(base.titleMedium, FontWeight.w600),
    titleSmall: body(base.titleSmall, FontWeight.w600),
    bodyLarge: body(base.bodyLarge),
    bodyMedium: body(base.bodyMedium),
    bodySmall: body(base.bodySmall),
    labelLarge: body(base.labelLarge, FontWeight.w600),
    labelMedium: body(base.labelMedium, FontWeight.w500),
    labelSmall: body(base.labelSmall, FontWeight.w500),
  );
}

/// The single place the font families are chosen.
TextTheme _textTheme(Brightness brightness) => _coffeeTextTheme(
      ThemeData(brightness: brightness).textTheme,
      // headlineFamily: GoogleFonts.cormorantGaramond().fontFamily,
      // bodyFamily: GoogleFonts.inter().fontFamily,
    );

ThemeData _build(ColorScheme scheme, {required Color scaffold}) {
  final compact = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CoffeeRadii.compact),
  );
  final card = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CoffeeRadii.card),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scaffold,
    textTheme: _textTheme(scheme.brightness),
    appBarTheme: AppBarTheme(
      backgroundColor: scaffold,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainer,
      elevation: 0,
      shape: card,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CoffeeRadii.large),
      ),
    ),
    chipTheme: ChipThemeData(shape: StadiumBorder(
      side: BorderSide(color: scheme.outlineVariant),
    )),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: compact),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(shape: compact),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: compact),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: scheme.secondary,
        shape: compact,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: scheme.secondary,
      foregroundColor: scheme.onSecondary,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CoffeeRadii.compact),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(CoffeeRadii.compact),
        borderSide: BorderSide(color: scheme.secondary, width: 2),
      ),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.focused)
              ? scheme.secondary
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: compact,
    ),
  );
}

/// The "Coffee" palette, following the same pattern as `AppTheme`.
class CoffeeTheme {
  static final light = _build(
    const ColorScheme(
      brightness: Brightness.light,
      primary: Color(0xFF6F4228),
      onPrimary: Color(0xFFFFFFFF),
      secondary: Color(0xFF987100),
      onSecondary: Color(0xFF070707),
      error: Color(0xFFBA1A1A),
      onError: Color(0xFFFFFFFF),
      surface: Color(0xFFFFEDE5),
      onSurface: Color(0xFF241409),
      surfaceContainer: Color(0xFFF3DED5),
      onSurfaceVariant: Color(0xFF51443D),
      outline: Color(0xFF84746C),
      outlineVariant: Color(0xFFD5C3BA),
    ),
    scaffold: const Color(0xFFFFEDE5),
  );

  static final dark = _build(
    const ColorScheme(
      brightness: Brightness.dark,
      primary: CoffeeColors.roastedCoffee,
      onPrimary: CoffeeColors.creamFoam,
      primaryContainer: Color(0xFF432413),
      onPrimaryContainer: Color(0xFFFFDBCA),
      secondary: CoffeeColors.amberSteam,
      onSecondary: CoffeeColors.espressoGround,
      secondaryContainer: Color(0xFF402D00),
      onSecondaryContainer: Color(0xFFFFDFA0),
      error: Color(0xFFFF897D),
      onError: Color(0xFF410002),
      surface: CoffeeColors.espressoGround,
      onSurface: CoffeeColors.creamFoam,
      surfaceContainerLow: Color(0xFF241309),
      surfaceContainer: CoffeeColors.mediumRoast,
      surfaceContainerHigh: CoffeeColors.roastElevated,
      onSurfaceVariant: CoffeeColors.latteBeige,
      outline: CoffeeColors.warmTaupe,
      outlineVariant: Color(0xFF51443D),
    ),
    scaffold: CoffeeColors.espressoGround,
  );
}
