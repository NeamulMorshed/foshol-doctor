import 'dart:io';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:fd_ui_kit/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// The bundled font is the one the plan measured (phase-1c decision P1c-2).
void main() {
  test('both weights are bundled at the measured sizes', () {
    expect(File('fonts/NotoSansBengali-Regular.ttf').lengthSync(), 103704);
    expect(File('fonts/NotoSansBengali-SemiBold.ttf').lengthSync(), 103024);
    expect(
      File('fonts/OFL.txt').readAsStringSync(),
      contains('SIL OPEN FONT LICENSE'),
    );
  });

  testWidgets('tests can load the real font and the icons', (tester) async {
    // File IO runs outside the test's fake clock.
    await tester.runAsync(() => loadFasolFonts(kitRoot: '.'));
  });

  testWidgets(
    'Latin, digits and punctuation missing from the Bangla font are laid '
    'out using the loaded Roboto fallback, not the tofu glyph (ruling R14)',
    (tester) async {
      // NotoSansBengali has no glyphs for these; without a loaded fallback they lay
      // out as the font's single .notdef (tofu) advance width, identical no matter
      // which of these characters is used. With Roboto loaded as the fallback (see
      // loadFasolFonts, run by this package's flutter_test_config before every
      // test), each character gets its own real Roboto advance width instead — so
      // the two laid-out widths below differ only when the fallback actually took
      // effect.
      const probe = 'ab:–'; // 'a', 'b', ':', an en dash (–).
      final withFallback = fasolTheme().textTheme.bodyMedium!;
      final withoutFallback = withFallback.copyWith(
        fontFamilyFallback: const [],
      );

      Future<double> layoutWidth(TextStyle style) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: fasolTheme(),
            home: Scaffold(
              body: Center(child: Text(probe, style: style)),
            ),
          ),
        );
        return tester.getSize(find.text(probe)).width;
      }

      final fallbackWidth = await layoutWidth(withFallback);
      final tofuWidth = await layoutWidth(withoutFallback);

      expect(
        fallbackWidth,
        isNot(closeTo(tofuWidth, 0.01)),
        reason:
            'expected Roboto glyph metrics ($fallbackWidth) to differ from '
            'the tofu-glyph width ($tofuWidth); they matched, which means '
            'the fallback did not reach layout',
      );
    },
  );
}
