import 'package:flutter/material.dart';

import 'tokens.dart';

// The kit's bundled Bangla font (phase-1c decision P1c-2).
const fasolFontFamily = 'NotoSansBengali';

// Noto Sans Bengali covers Bengali script only: no Latin letters, ASCII digits, comma,
// hyphen, en or em dash, parentheses or %. The declared fallback resolves to
// `packages/fd_ui_kit/Roboto` (ThemeData's `package:` prefixes it), which exists only
// in tests, where loadFasolFonts registers it. On a phone that family isn't found, so
// the engine falls back to the system font: Roboto on stock Android, the OEM's own
// font elsewhere (ruling R14).
const fasolFontFallback = ['Roboto'];

// Large type and big touch targets for first-time smartphone users, in the prototype's
// palette (amendment-03 §5). Body text never goes below 16sp (reconciliation C10).
ThemeData fasolTheme({Brightness brightness = Brightness.light}) {
  final c = brightness == Brightness.dark
      ? FasolColors.dark
      : FasolColors.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.onAccent,
    primaryContainer: c.accentSoft,
    onPrimaryContainer: c.accentStrong,
    secondary: c.accentStrong,
    onSecondary: c.onAccent,
    tertiary: c.gold,
    onTertiary: c.onGold,
    tertiaryContainer: c.goldSoft,
    onTertiaryContainer: c.goldText,
    error: c.warn,
    onError: brightness == Brightness.dark ? c.ground : c.surface,
    errorContainer: c.warnSoft,
    onErrorContainer: c.warnText,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkSoft,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.ground,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surfaceAlt,
    surfaceContainerHighest: c.surfaceAlt,
    outline: c.border,
    outlineVariant: c.border,
  );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: fasolFontFamily,
    fontFamilyFallback: fasolFontFallback,
    package: 'fd_ui_kit',
    scaffoldBackgroundColor: c.ground,
  );
  final t = base.textTheme;
  // Room above and below for Bangla conjuncts and vowel signs.
  const body = TextStyle(height: 1.45);
  final text = t.copyWith(
    headlineMedium: t.headlineMedium?.copyWith(
      fontSize: 26,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    headlineSmall: t.headlineSmall?.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      height: 1.35,
    ),
    titleLarge: t.titleLarge?.copyWith(
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.4,
    ),
    titleMedium: t.titleMedium?.copyWith(
      fontSize: 18,
      fontWeight: FontWeight.w600,
      height: 1.4,
    ),
    bodyLarge: t.bodyLarge?.merge(body).copyWith(fontSize: 18),
    bodyMedium: t.bodyMedium?.merge(body).copyWith(fontSize: 16),
    bodySmall: t.bodySmall
        ?.merge(body)
        .copyWith(fontSize: 16, color: c.inkSoft),
    labelLarge: t.labelLarge?.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w600,
    ),
    labelMedium: t.labelMedium?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
    labelSmall: t.labelSmall?.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w600,
    ),
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(FasolSize.buttonRadius),
  );
  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: c.ground,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FasolSize.cardRadius),
        side: BorderSide(color: c.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(FasolSize.tap, FasolSize.primaryTap),
        shape: buttonShape,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(FasolSize.tap, FasolSize.tap),
        shape: buttonShape,
        foregroundColor: c.ink,
        side: BorderSide(color: c.border, width: 1.5),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(FasolSize.tap, FasolSize.tap),
        foregroundColor: c.accentStrong,
        textStyle: text.labelLarge,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(FasolSize.buttonRadius),
        borderSide: BorderSide(color: c.border),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      linearTrackColor: c.accentSoft,
    ),
    dividerTheme: DividerThemeData(color: c.border),
  );
}
