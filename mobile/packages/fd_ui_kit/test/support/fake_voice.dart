import 'dart:async';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

// A voice whose lines take as long as the test says: each say waits on its own
// completer until [finish] completes it, so a test can act while a line is playing.
final class GatedVoice implements Voice {
  final said = <String>[];
  final _playing = <Completer<bool>>[];
  var stops = 0;

  @override
  Future<bool> say(SpokenLine line) {
    said.add(line.key);
    final done = Completer<bool>();
    _playing.add(done);
    return done.future;
  }

  // Ends the oldest line still playing; false when it couldn't be sounded.
  void finish({bool sounded = true}) => _playing.removeAt(0).complete(sounded);

  @override
  Future<void> stop() async => stops++;
}

// Remembers what it was asked to say. Keys in [silent] can't be sounded.
final class FakeVoice implements Voice {
  FakeVoice({this.silent = const {}});

  final Set<String> silent;
  final said = <String>[];
  var stops = 0;

  @override
  Future<bool> say(SpokenLine line) async {
    said.add(line.key);
    return !silent.contains(line.key);
  }

  @override
  Future<void> stop() async => stops++;
}

Widget harness(
  Widget child, {
  required Voice voice,
  Map<String, String> texts = const {},
  ThemeData? theme,
}) => MaterialApp(
  theme: theme,
  home: SpokenScope(
    lookup: (key) =>
        texts.containsKey(key) ? SpokenLine(key: key, text: texts[key]!) : null,
    voice: voice,
    child: child,
  ),
);
