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

  testWidgets(
    "a speaker tapped during the entry lines cancels the rest of the entry",
    (tester) async {
      final voice = GatedVoice();
      await tester.pumpWidget(
        harness(
          const SpokenScreen(
            lines: ['a.one', 'a.two', 'a.three'],
            body: SpeakButton(lines: ['b.one', 'b.two']),
          ),
          voice: voice,
        ),
      );
      await tester.pump();
      expect(voice.said, ['a.one']);

      await tester.tap(find.byType(SpeakButton));
      await tester.pump();
      // a.one returns when the voice is stopped, as just_audio's play() does.
      voice.finish();
      await tester.pump();
      voice.finish();
      await tester.pump();
      voice.finish();
      await tester.pumpAndSettle();

      final buttonStart = voice.said.indexOf('b.one');
      expect(buttonStart, isNot(-1));
      expect(voice.said.sublist(buttonStart), ['b.one', 'b.two']);
      expect(voice.said, isNot(contains('a.two')));
    },
  );

  testWidgets('leaving a screen does not cancel the next one\'s speech', (
    tester,
  ) async {
    const old = Expanded(
      key: Key('old'),
      child: SpokenScreen(lines: ['a.one'], body: SizedBox()),
    );
    const next = Expanded(
      key: Key('next'),
      child: SpokenScreen(lines: ['b.one', 'b.two'], body: SizedBox()),
    );
    final voice = GatedVoice();
    await tester.pumpWidget(
      harness(const Column(children: [old]), voice: voice),
    );
    await tester.pump();
    voice.finish();
    await tester.pump();

    // The next screen starts speaking, as a pushed route does, while the old one is
    // still there; then the old one is disposed, as when the transition ends.
    await tester.pumpWidget(
      harness(const Column(children: [old, next]), voice: voice),
    );
    await tester.pump();
    expect(voice.said.last, 'b.one');
    final stopsBefore = voice.stops;

    await tester.pumpWidget(
      harness(const Column(children: [next]), voice: voice),
    );
    voice.finish();
    await tester.pump();
    voice.finish();
    await tester.pumpAndSettle();

    expect(voice.stops, stopsBefore);
    expect(voice.said.sublist(voice.said.indexOf('b.one')), ['b.one', 'b.two']);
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
