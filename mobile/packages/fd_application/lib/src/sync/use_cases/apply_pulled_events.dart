import 'package:fd_domain/fd_domain.dart';

import '../ports/pull_gateway.dart';
import '../ports/pulled_event_store.dart';
import '../ports/sync_gateway.dart';

sealed class PullOutcome {
  const PullOutcome();
}

final class PulledUpToDate extends PullOutcome {
  const PulledUpToDate({
    required this.stored,
    required this.keptRaw,
    required this.serverTime,
  });

  final int stored;
  final int keptRaw;

  // Null when no page came back; otherwise the last page's, for clock-offset correction.
  final DateTime? serverTime;
}

final class PullUnavailable extends PullOutcome {
  const PullUnavailable(this.message);

  final String message;
}

// Pulls pages after the stored cursor until the server has no more (amendment-01 rev 2
// §3.3). Readable events join their cases; anything else is kept raw, so one unreadable
// event never stops the cursor.
final class ApplyPulledEvents {
  const ApplyPulledEvents({
    required this.gateway,
    required this.store,
    this.pageSize = 200,
    this.maxPages = 50,
  }) : assert(pageSize > 0 && pageSize <= 500);

  final PullGateway gateway;
  final PulledEventStore store;
  final int pageSize;

  // Caps one sync run; the next run carries on from the stored cursor.
  final int maxPages;

  Future<PullOutcome> call() async {
    var cursor = await store.pullCursor();
    var stored = 0;
    var keptRaw = 0;
    DateTime? serverTime;
    for (var n = 0; n < maxPages; n++) {
      final PullPage page;
      try {
        page = await gateway.pull(cursor: cursor, limit: pageSize);
      } on SyncFailure catch (failure) {
        return PullUnavailable(failure.message);
      }
      final (events, raw) = _read(page.events);
      await store.applyPage(
        events: events,
        raw: raw,
        nextCursor: page.nextCursor,
      );
      stored += events.length;
      keptRaw += raw.length;
      serverTime = page.serverTime;
      cursor = page.nextCursor;
      if (!page.hasMore) break;
    }
    return PulledUpToDate(
      stored: stored,
      keptRaw: keptRaw,
      serverTime: serverTime,
    );
  }

  // Run after an app upgrade: raw events this version can read join their cases.
  Future<int> retryRaw() async {
    final (events, _) = _read(await store.rawEvents());
    if (events.isNotEmpty) await store.promoteRaw(events);
    return events.length;
  }

  static (List<(CaseEvent, int)>, List<PulledEvent>) _read(
    List<PulledEvent> pulled,
  ) {
    final events = <(CaseEvent, int)>[];
    final raw = <PulledEvent>[];
    for (final p in pulled) {
      try {
        events.add((CaseEvent.fromJson(p.json), p.serverSeq));
      } catch (_) {
        // Unknown type, a server-authored type (Phase 2), or a shape this version can't
        // read: whatever the reason, keep it for later.
        raw.add(p);
      }
    }
    return (events, raw);
  }
}
