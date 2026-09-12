import 'dart:io';

import 'package:fd_ui_kit/testing.dart';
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
}
