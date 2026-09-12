import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_voice.dart';

SpokenLine line(String key) => SpokenLine(key: key, text: key);

void main() {
  test('says its lines in order, and reports that they all sounded', () async {
    final voice = FakeVoice();
    final sequencer = SpeechSequencer(voice);

    expect(await sequencer.play(['a.one', 'a.two'], line: line), isTrue);
    expect(voice.said, ['a.one', 'a.two']);
  });

  test('reports false when a line could not sound', () async {
    final sequencer = SpeechSequencer(FakeVoice(silent: {'a.one'}));

    expect(await sequencer.play(['a.one', 'a.two'], line: line), isFalse);
  });

  test(
    'a second play stops the first: its remaining lines are never said',
    () async {
      final voice = GatedVoice();
      final sequencer = SpeechSequencer(voice);

      final first = sequencer.play(['a.one', 'a.two', 'a.three'], line: line);
      await pumpEventQueue();
      expect(voice.said, ['a.one']);

      final second = sequencer.play(['b.one', 'b.two'], line: line);
      await pumpEventQueue();
      // The first line returns once the voice is stopped, as just_audio's play() does.
      voice.finish();
      expect(await first, isTrue);
      voice.finish();
      await pumpEventQueue();
      voice.finish();
      expect(await second, isTrue);

      expect(voice.said, ['a.one', 'b.one', 'b.two']);
    },
  );

  test('a line cut short by a newer play does not count as silent', () async {
    final voice = GatedVoice();
    final sequencer = SpeechSequencer(voice);

    final first = sequencer.play(['a.one', 'a.two'], line: line);
    await pumpEventQueue();
    final second = sequencer.play(['b.one'], line: line);
    await pumpEventQueue();
    // A clip still loading when it's stopped comes back unsounded.
    voice.finish(sounded: false);
    expect(await first, isTrue);
    voice.finish();
    expect(await second, isTrue);
  });

  test("stop with an owner does not cancel another owner's sequence", () async {
    final voice = GatedVoice();
    final sequencer = SpeechSequencer(voice);
    final screen = Object();
    final other = Object();

    final playing = sequencer.play(
      ['a.one', 'a.two'],
      line: line,
      owner: screen,
    );
    await pumpEventQueue();
    final stopsBefore = voice.stops;

    await sequencer.stop(owner: other);
    voice.finish();
    await pumpEventQueue();
    voice.finish();
    await playing;

    expect(voice.stops, stopsBefore);
    expect(voice.said, ['a.one', 'a.two']);
  });

  test("stop with the owner's own key cancels its sequence", () async {
    final voice = GatedVoice();
    final sequencer = SpeechSequencer(voice);
    final screen = Object();

    final playing = sequencer.play(
      ['a.one', 'a.two'],
      line: line,
      owner: screen,
    );
    await pumpEventQueue();
    final stopsBefore = voice.stops;

    await sequencer.stop(owner: screen);
    voice.finish();
    await playing;

    expect(voice.stops, stopsBefore + 1);
    expect(voice.said, ['a.one']);
  });

  testWidgets('every SpokenScope over one voice shares one sequencer', (
    tester,
  ) async {
    final voice = FakeVoice();
    SpokenScope? first;
    SpokenScope? second;
    await tester.pumpWidget(
      harness(
        Builder(
          builder: (context) {
            first = SpokenScope.of(context);
            return SpokenScope(
              lookup: (_) => null,
              voice: voice,
              child: Builder(
                builder: (context) {
                  second = SpokenScope.of(context);
                  return const SizedBox();
                },
              ),
            );
          },
        ),
        voice: voice,
      ),
    );

    expect(identical(first!.sequencer, second!.sequencer), isTrue);
  });
}
