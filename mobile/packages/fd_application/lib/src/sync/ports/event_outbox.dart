import 'package:fd_domain/fd_domain.dart';

import 'sync_gateway.dart';

// The device side of sync. CaseEventStore.append fills it in the same transaction as
// the events (plan §3.2).
abstract interface class EventOutbox {
  // Events the server hasn't accepted yet, oldest first (device_seq order).
  Future<List<CaseEvent>> pending({required int limit});

  // Records each accepted event's server_seq; accepted events leave the outbox.
  Future<void> markAccepted(List<AcceptedEvent> accepted);

  // Permanent rejections move to the dead-letter table, so they never block the
  // outbox (plan §4.3).
  Future<void> deadLetter(List<RejectedEvent> rejected);

  // Retryable rejections stay in the outbox, but pending skips them until `delay` has
  // passed, so they never crowd newer events out of a push (ADR-0005).
  Future<void> defer(List<RejectedEvent> rejected, Duration delay);
}
