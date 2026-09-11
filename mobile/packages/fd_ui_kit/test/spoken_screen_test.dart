import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

const screen = SpokenScreen(lines: ['a.one', 'a.two'], body: SizedBox());

void main() {
  testWidgets('speaks its lines in order on entry', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();

    expect(voice.said, ['a.one', 'a.two']);
  });

  testWidgets('the repeat button is always there and says them again', (
    tester,
  ) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('repeat')));
    await tester.pumpAndSettle();

    expect(voice.said, ['a.one', 'a.two', 'a.one', 'a.two']);
  });

  testWidgets('a line that cannot sound shows the marker', (tester) async {
    final voice = FakeVoice(silent: {'a.two'});
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sound-unavailable')), findsOneWidget);
  });

  testWidgets('no marker when every line sounds', (tester) async {
    await tester.pumpWidget(harness(screen, voice: FakeVoice()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('sound-unavailable')), findsNothing);
  });

  testWidgets('leaving the screen stops the voice', (tester) async {
    final voice = FakeVoice();
    await tester.pumpWidget(harness(screen, voice: voice));
    await tester.pumpAndSettle();
    final before = voice.stops;

    await tester.pumpWidget(harness(const SizedBox(), voice: voice));

    expect(voice.stops, before + 1);
  });

  testWidgets('extra actions sit beside the repeat button', (tester) async {
    await tester.pumpWidget(
      harness(
        const SpokenScreen(
          lines: [],
          body: SizedBox(),
          actions: [Icon(Icons.cloud, key: Key('extra'))],
        ),
        voice: FakeVoice(),
      ),
    );

    expect(find.byKey(const Key('extra')), findsOneWidget);
    expect(find.byKey(const Key('repeat')), findsOneWidget);
  });
}
