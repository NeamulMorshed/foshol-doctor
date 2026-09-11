import 'package:flutter/foundation.dart';

// One line of copy with its sound (plan global constraints: no text without audio).
@immutable
final class SpokenLine {
  const SpokenLine({
    required this.key,
    required this.text,
    this.audio,
    this.placeholder = false,
  });

  final String key;
  final String text;

  // The recorded clip, when there is one.
  final Uri? audio;

  // No clip yet; dev and staging may speak the text instead (phase-1b decision P1b-7).
  final bool placeholder;
}
