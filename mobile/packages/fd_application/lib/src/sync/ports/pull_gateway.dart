// One pulled item as received. Kept as contract JSON so a type this app doesn't know yet
// can be stored raw and read again after an upgrade (plan §4.2).
final class PulledEvent {
  const PulledEvent({required this.serverSeq, required this.json});

  final int serverSeq;
  final Map<String, Object?> json;
}

final class PullPage {
  const PullPage({
    required this.events,
    required this.nextCursor,
    required this.hasMore,
    required this.serverTime,
  });

  final List<PulledEvent> events;
  final int nextCursor;
  final bool hasMore;
  final DateTime serverTime;
}

// GET /v1/sync/pull. Throws SyncFailure when the page can't be fetched.
abstract interface class PullGateway {
  Future<PullPage> pull({required int cursor, required int limit});
}
