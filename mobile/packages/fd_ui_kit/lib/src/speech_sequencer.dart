import 'spoken_line.dart';
import 'voice.dart';

// One sequence of lines at a time over one voice (phase-1c final review, Important 2).
// The app's voice plays through a single audio player, and a stopped line returns as if
// it had finished; two loops over it would cut each other off in turn. A new play or a
// stop bumps the run counter, and a superseded sequence ends before its next line.
class SpeechSequencer {
  SpeechSequencer(this.voice);

  final Voice voice;

  var _run = 0;

  // Who started the latest sequence, so a screen that's leaving stops only its own.
  Object? _owner;

  // Says each key's line in order. False if any line it said couldn't sound; true
  // otherwise, including when a newer play or stop cut it short.
  Future<bool> play(
    List<String> keys, {
    required SpokenLine Function(String key) line,
    Object? owner,
  }) async {
    final run = ++_run;
    _owner = owner;
    await voice.stop();
    var sounded = true;
    for (final key in keys) {
      if (run != _run) break;
      final ok = await voice.say(line(key));
      // A line stopped by a newer play or a stop hadn't failed; it was cut short.
      if (run != _run) break;
      if (!ok) sounded = false;
    }
    return sounded;
  }

  // Cancels the sequence and stops the voice. With an owner, only when the latest
  // sequence is that owner's, so it never cuts off the next screen's lines.
  Future<void> stop({Object? owner}) async {
    if (owner != null && !identical(owner, _owner)) return;
    _run++;
    _owner = null;
    await voice.stop();
  }
}
