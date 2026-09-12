import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double minHeight(ButtonStyle? style) =>
    style!.minimumSize!.resolve(<WidgetState>{})!.height;

void main() {
  test('light: the prototype ground behind screens, its green as primary', () {
    final theme = fasolTheme();
    expect(theme.brightness, Brightness.light);
    expect(theme.scaffoldBackgroundColor, FasolColors.light.ground);
    expect(theme.colorScheme.primary, FasolColors.light.accent);
    expect(theme.colorScheme.onSurface, FasolColors.light.ink);
  });

  test('dark uses the dark palette', () {
    final theme = fasolTheme(brightness: Brightness.dark);
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, FasolColors.dark.ground);
    expect(theme.colorScheme.primary, FasolColors.dark.accent);
  });

  test('text is the bundled font, and every content style is 16sp or more', () {
    final text = fasolTheme().textTheme;
    for (final style in [
      text.headlineMedium,
      text.headlineSmall,
      text.titleLarge,
      text.titleMedium,
      text.bodyLarge,
      text.bodyMedium,
      text.bodySmall,
      text.labelLarge,
      text.labelMedium,
      text.labelSmall,
    ]) {
      expect(style!.fontFamily, 'packages/fd_ui_kit/$fasolFontFamily');
    }
    for (final (name, style) in [
      ('bodyLarge', text.bodyLarge),
      ('bodyMedium', text.bodyMedium),
      ('bodySmall', text.bodySmall),
      ('titleMedium', text.titleMedium),
      ('titleLarge', text.titleLarge),
      ('headlineSmall', text.headlineSmall),
      ('headlineMedium', text.headlineMedium),
      ('labelLarge', text.labelLarge),
      ('labelMedium', text.labelMedium),
      ('labelSmall', text.labelSmall),
    ]) {
      expect(style!.fontSize, greaterThanOrEqualTo(16), reason: name);
    }
  });

  test(
    'Latin, digits and punctuation the Bangla font lacks fall back to Roboto',
    () {
      final text = fasolTheme().textTheme;
      for (final style in [
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.titleMedium,
        text.labelLarge,
        text.headlineMedium,
      ]) {
        expect(style!.fontFamilyFallback, isNotEmpty);
        expect(style.fontFamilyFallback!.last, endsWith('Roboto'));
      }
    },
  );

  test('buttons are at least 48dp; the filled one 56dp', () {
    final theme = fasolTheme();
    expect(minHeight(theme.filledButtonTheme.style), greaterThanOrEqualTo(56));
    expect(
      minHeight(theme.outlinedButtonTheme.style),
      greaterThanOrEqualTo(48),
    );
    expect(minHeight(theme.textButtonTheme.style), greaterThanOrEqualTo(48));
  });

  test('every colour-scheme on/fill pair is readable in both brightnesses', () {
    for (final brightness in Brightness.values) {
      final scheme = fasolTheme(brightness: brightness).colorScheme;
      final pairs = <String, (Color, Color)>{
        'onPrimary/primary': (scheme.onPrimary, scheme.primary),
        'onPrimaryContainer/primaryContainer': (
          scheme.onPrimaryContainer,
          scheme.primaryContainer,
        ),
        'onSecondary/secondary': (scheme.onSecondary, scheme.secondary),
        'onTertiary/tertiary': (scheme.onTertiary, scheme.tertiary),
        'onTertiaryContainer/tertiaryContainer': (
          scheme.onTertiaryContainer,
          scheme.tertiaryContainer,
        ),
        'onError/error': (scheme.onError, scheme.error),
        'onErrorContainer/errorContainer': (
          scheme.onErrorContainer,
          scheme.errorContainer,
        ),
        'onSurface/surface': (scheme.onSurface, scheme.surface),
        'onSurfaceVariant/surface': (scheme.onSurfaceVariant, scheme.surface),
      };
      for (final entry in pairs.entries) {
        final (fg, bg) = entry.value;
        expect(
          contrastRatio(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$brightness: ${entry.key}',
        );
      }
    }
  });
}
