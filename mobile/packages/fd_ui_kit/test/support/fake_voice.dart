import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';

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
