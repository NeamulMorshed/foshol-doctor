import '../../shared/device_context.dart';
import '../ports/event_outbox.dart';
import '../ports/sync_gateway.dart';

sealed class PushOutcome {
  const PushOutcome();
}

final class NothingToPush extends PushOutcome {
  const NothingToPush();
}

final class Pushed extends PushOutcome {
  const Pushed({
    required this.accepted,
    required this.deadLettered,
    required this.retryLater,
  });

  final int accepted;
  final int deadLettered;
  final int retryLater;
}

final class SyncUnavailable extends PushOutcome {
  const SyncUnavailable(this.message);

  final String message;
}

// Pushes one batch of pending events. Accepted events leave the outbox with their
// server_seq; permanent rejections are dead-lettered; retryable ones wait retryDelay
// before a push takes them again (plan §4.3, ADR-0005).
final class PushPendingEvents {
  const PushPendingEvents({
    required this.outbox,
    required this.gateway,
    required this.device,
    this.batchSize = maxBatch,
  }) : assert(batchSize > 0 && batchSize <= maxBatch);

  // contracts/sync/v1/push-request.schema.json allows at most 200 events.
  static const maxBatch = 200;

  // A retryable rejection (today only profile_claimed) waits this long, so a backlog
  // of them can't fill every batch and hold back the events behind them.
  static const retryDelay = Duration(hours: 6);

  final EventOutbox outbox;
  final SyncGateway gateway;
  final DeviceContext device;
  final int batchSize;

  Future<PushOutcome> call() async {
    final events = await outbox.pending(limit: batchSize);
    if (events.isEmpty) return const NothingToPush();

    final PushResult result;
    try {
      result = await gateway.push(deviceId: device.deviceId, events: events);
    } on SyncFailure catch (failure) {
      return SyncUnavailable(failure.message);
    }

    await outbox.markAccepted(result.accepted);
    final permanent = [
      for (final r in result.rejected)
        if (!r.retryable) r,
    ];
    final retryable = [
      for (final r in result.rejected)
        if (r.retryable) r,
    ];
    await outbox.deadLetter(permanent);
    await outbox.defer(retryable, retryDelay);
    return Pushed(
      accepted: result.accepted.length,
      deadLettered: permanent.length,
      retryLater: retryable.length,
    );
  }
}
