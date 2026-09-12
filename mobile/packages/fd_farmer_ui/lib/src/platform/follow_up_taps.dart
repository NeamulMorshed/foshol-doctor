import 'package:fd_domain/fd_domain.dart';

// A tapped follow-up notification opens that case's follow-up (plan §3.2).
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
