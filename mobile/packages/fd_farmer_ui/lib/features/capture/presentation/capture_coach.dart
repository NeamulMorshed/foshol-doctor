import 'package:fd_domain/fd_domain.dart';

import '../../../src/app/ui_keys.dart';

// Live coaching (flows §5.2). One correction at a time, spoken when it changes, never
// more often than every few seconds. The shutter waits for a usable frame, and unlocks
// after a while so nobody is trapped at the camera; that photo then goes through the
// quality screen ("use anyway").
final class CaptureCoach {
  CaptureCoach({
    required DateTime Function() now,
    this.analyseEvery = const Duration(milliseconds: 150),
    this.speakEvery = const Duration(seconds: 3),
    this.unlockAfter = const Duration(seconds: 8),
  }) : _now = now;

  final DateTime Function() _now;
  final Duration analyseEvery;
  final Duration speakEvery;
  final Duration unlockAfter;

  // The latest analysed frame's problems, worst first.
  List<QualityProblem> problems = const [];

  var _seenFrame = false;
  DateTime? _lastAnalysed;
  DateTime? _unusableSince;
  String? _lastHint;
  DateTime? _lastSpoken;

  // A few frames a second is enough (S1: at least 5 analysed frames/s).
  bool shouldAnalyse() {
    final now = _now();
    if (_lastAnalysed case final last?
        when now.difference(last) < analyseEvery) {
      return false;
    }
    _lastAnalysed = now;
    return true;
  }

  // Takes one frame's problems; returns the hint to speak now, or null.
  String? onFrame(List<QualityProblem> frameProblems) {
    final now = _now();
    _seenFrame = true;
    problems = frameProblems;
    _unusableSince = frameProblems.isEmpty ? null : (_unusableSince ?? now);
    final hint = hintKey;
    final due =
        _lastSpoken == null || now.difference(_lastSpoken!) >= speakEvery;
    if (hint == _lastHint || !due) return null;
    _lastHint = hint;
    _lastSpoken = now;
    return hint;
  }

  String get hintKey {
    if (!_seenFrame) return UiKeys.captureShowLeaf;
    if (problems.isEmpty) return UiKeys.captureReady;
    return hintFor(problems.first);
  }

  bool get shutterEnabled {
    if (!_seenFrame) return false;
    final since = _unusableSince;
    return since == null || _now().difference(since) >= unlockAfter;
  }
}

String hintFor(QualityProblem problem) => switch (problem) {
  QualityProblem.tooDark => UiKeys.captureMoreLight,
  QualityProblem.glare => UiKeys.captureLessGlare,
  QualityProblem.blurry => UiKeys.captureHoldSteady,
};

// What the quality screen says was wrong (flows §5.2, one sentence).
String problemKey(QualityProblem problem) => switch (problem) {
  QualityProblem.blurry => UiKeys.qualityBlurry,
  QualityProblem.tooDark => UiKeys.qualityTooDark,
  QualityProblem.glare => UiKeys.qualityGlare,
};
