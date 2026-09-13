import 'package:fd_domain/fd_domain.dart';

// A tapped follow-up notification opens that case's follow-up (plan §3.2). The tap
// that launched the app is returned by `launchedWith()` and is never repeated on
// `taps` — an implementation that can't tell the two apart should still only report a
// case once between them, since `FasolApp` treats each as a distinct source and only
// de-duplicates a case that is already the open follow-up (F1).
abstract interface class FollowUpTaps {
  // The case whose notification launched the app, if one did.
  Future<CaseId?> launchedWith();

  // Taps while the app is running.
  Stream<CaseId> get taps;
}

final class NoFollowUpTaps implements FollowUpTaps {
  const NoFollowUpTaps();

  @override
  Future<CaseId?> launchedWith() async => null;

  @override
  Stream<CaseId> get taps => const Stream.empty();
}
