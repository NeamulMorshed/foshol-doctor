import 'package:fd_domain/fd_domain.dart';

final class AcceptedEvent {
  const AcceptedEvent({
    required this.eventId,
    required this.serverSeq,
    required this.duplicate,
  });

  final EventId eventId;
  final int serverSeq;
  final bool duplicate;
}

final class RejectedEvent {
  const RejectedEvent({
    required this.eventId,
    required this.reason,
    required this.retryable,
  });

  final EventId eventId;
  final String reason;
  final bool retryable;
}

final class PushResult {
  const PushResult({required this.accepted, required this.rejected});

  final List<AcceptedEvent> accepted;
  final List<RejectedEvent> rejected;
}

// The batch failed as a whole: no network, no auth, a server error. Adapters translate
// their own exceptions into this, so none crosses into the application layer
// (amendment-01 rev 2 §3.4).
base class SyncFailure implements Exception {
  const SyncFailure(this.message);

  final String message;

  @override
  String toString() => 'SyncFailure: $message';
}

abstract interface class SyncGateway {
  Future<PushResult> push({
    required DeviceId deviceId,
    required List<CaseEvent> events,
  });
}
