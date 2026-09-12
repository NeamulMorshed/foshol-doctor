import 'package:flutter/widgets.dart';

import 'speech_sequencer.dart';
import 'spoken_line.dart';
import 'voice.dart';

typedef LineLookup = SpokenLine? Function(String key);

// Hands the kit its copy and its voice. fd_farmer_ui fills the lookup from the pack
// (the kit can't see fd_application, plan §3.1).
class SpokenScope extends InheritedWidget {
  const SpokenScope({
    super.key,
    required this.lookup,
    required this.voice,
    required super.child,
  });

  final LineLookup lookup;
  final Voice voice;

  static SpokenScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SpokenScope>();
    assert(scope != null, 'no SpokenScope above this widget');
    return scope!;
  }

  // An unknown key shows itself and can't sound. The pack test (Task 6) keeps that from
  // shipping.
  SpokenLine line(String key) => lookup(key) ?? SpokenLine(key: key, text: key);

  // One sequencer per voice, so every scope over it (and every rebuild) shares the one
  // sequence in flight.
  static final _sequencers = Expando<SpeechSequencer>();

  SpeechSequencer get sequencer =>
      _sequencers[voice] ??= SpeechSequencer(voice);

  // Says [keys] in order, cancelling whatever sequence was playing. False if a line
  // couldn't sound.
  Future<bool> play(List<String> keys, {Object? owner}) =>
      sequencer.play(keys, line: line, owner: owner);

  @override
  bool updateShouldNotify(SpokenScope oldWidget) =>
      oldWidget.lookup != lookup || oldWidget.voice != voice;
}
