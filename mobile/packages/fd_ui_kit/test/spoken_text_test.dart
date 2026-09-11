import 'package:fd_ui_kit/fd_ui_kit.dart';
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
}
