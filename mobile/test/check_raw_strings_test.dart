import 'package:test/test.dart';

import '../tool/check_raw_strings.dart';

void main() {
  test('a Text literal is a violation, with its file and line', () {
    expect(
      rawStringViolations({
        'home.dart': "const x = 1;\n    child: Text('হোম'),",
      }),
      ["home.dart:2: child: Text('হোম'),"],
    );
  });

  test('a TextSpan literal is a violation', () {
    expect(
      rawStringViolations({'a.dart': "TextSpan(text: 'x')"}),
      hasLength(1),
    );
  });

  test('SpokenText keys and non-literal Text are fine', () {
    expect(
      rawStringViolations({
        'a.dart': "SpokenText('ui.nav.home')\nText(banglaDigits(count))",
      }),
      isEmpty,
    );
  });

  test(
    'a Text literal the formatter wrapped onto its own line is a violation',
    () {
      expect(
        rawStringViolations({
          'a.dart': "Text(\n  'একটি দীর্ঘ বাংলা বাক্য এখানে থাকবে',\n)",
        }),
        hasLength(1),
      );
    },
  );

  test('a wrapped TextSpan(text: ...) literal is a violation', () {
    expect(
      rawStringViolations({
        'a.dart': "TextSpan(\n  text: 'একটি দীর্ঘ বাংলা বাক্য এখানে থাকবে',\n)",
      }),
      hasLength(1),
    );
  });

  test('a wrapped SpokenText( key is fine', () {
    expect(
      rawStringViolations({'a.dart': "SpokenText(\n  'ui.nav.home',\n)"}),
      isEmpty,
    );
  });
}
