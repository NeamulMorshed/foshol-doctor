import 'package:fd_domain/fd_domain.dart';

import 'pull_gateway.dart';

// The device side of pull. Pulled events join their case with a server_seq and never
// enter the outbox.
abstract interface class PulledEventStore {
  Future<int> pullCursor();

  // Stores readable events with their server_seq, keeps the rest raw, and moves the
  // cursor, all in one transaction.
  Future<void> applyPage({
    required List<(CaseEvent, int)> events,
    required List<PulledEvent> raw,
    required int nextCursor,
  });

  // Raw events, oldest server_seq first.
  Future<List<PulledEvent>> rawEvents();

  // Moves raw events that this app version can now read into their cases.
  Future<void> promoteRaw(List<(CaseEvent, int)> events);
}
