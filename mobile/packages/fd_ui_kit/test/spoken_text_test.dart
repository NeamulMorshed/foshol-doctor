import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

void main() {
  testWidgets('shows the pack text for its key', (tester) async {
    await tester.pumpWidget(
      harness(
        const SpokenText('ui.nav.home'),
        voice: FakeVoice(),
        texts: {'ui.nav.home': 'হোম'},
      ),
    );

    expect(find.text('হোম'), findsOneWidget);
  });

  testWidgets('an unknown key shows itself, so a missing line is visible', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(const SpokenText('ui.not.a_key'), voice: FakeVoice()),
    );

    expect(find.text('ui.not.a_key'), findsOneWidget);
  });

  testWidgets('with speakOnTap, a tap says the line', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(
      harness(
        const SpokenText('ui.nav.home', speakOnTap: true),
        voice: voice,
        texts: {'ui.nav.home': 'হোম'},
      ),
    );

    await tester.tap(find.text('হোম'));

    expect(voice.said, ['ui.nav.home']);
  });

  testWidgets('with speakOnTap, the tap target meets the 48dp floor', (
    tester,
  ) async {
    // In a Scaffold under the real theme, centered, like a line inside a Column or a
    // Card, rather than bare and stretched to the test window: real screens never hand
    // SpokenText tight full-screen, Material-less constraints the way a bare
    // MaterialApp home does.
    await tester.pumpWidget(
      harness(
        const Scaffold(
          body: Center(child: SpokenText('ui.nav.home', speakOnTap: true)),
        ),
        voice: FakeVoice(),
        texts: {'ui.nav.home': 'হোম'},
        theme: fasolTheme(),
      ),
    );

    final size = tester.getSize(
      find.ancestor(
        of: find.text('হোম'),
        matching: find.byType(GestureDetector),
      ),
    );
    expect(size.height, greaterThanOrEqualTo(FasolSize.tap));
  });

  testWidgets('without speakOnTap, a one-line text is not forced to 48dp', (
    tester,
  ) async {
    await tester.pumpWidget(
      harness(
        const Scaffold(body: Center(child: SpokenText('ui.nav.home'))),
        voice: FakeVoice(),
        texts: {'ui.nav.home': 'হোম'},
        theme: fasolTheme(),
      ),
    );

    final size = tester.getSize(find.text('হোম'));
    expect(size.height, lessThan(FasolSize.tap));
  });
}
