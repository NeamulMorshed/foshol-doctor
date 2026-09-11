import 'package:fd_domain/fd_domain.dart';

import '../../cases/ports/case_event_store.dart';
import '../../content/ports/agronomy_rules.dart';
import '../../shared/device_context.dart';
import '../../shared/ports/clock.dart';
import '../../shared/ports/id_generator.dart';

sealed class ConsentOutcome {
  const ConsentOutcome();
}

final class ConsentRecorded extends ConsentOutcome {
  const ConsentRecorded(this.event, this.status);

  final CaseEvent event;
  final ConsentStatus status;
}

final class ConsentCommandRejected extends ConsentOutcome {
  const ConsentCommandRejected(this.reason);

  final ConsentRejection reason;
}

// Appends to a profile's consent stream, whose case_id is the profile_id (decision
// P1a-4). The event syncs through the outbox like any other.
final class RecordConsent {
  const RecordConsent({
    required this.store,
    required this.rules,
    required this.clock,
    required this.ids,
    required this.device,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final AgronomyRules rules;
  final Clock clock;
  final IdGenerator ids;
  final DeviceContext device;
  final EventCodec codec;

  Future<ConsentOutcome> call({
    required ProfileId profileId,
    required ConsentCommand command,
  }) async {
    final stream = CaseId(profileId);
    final events = await store.eventsFor(stream);
    final status = ConsentRules.statusOf([
      for (final e in events) codec.decode(e),
    ]);
    switch (ConsentRules.decide(command, status)) {
      case ConsentRejected(:final reason):
        return ConsentCommandRejected(reason);
      case ConsentAccepted(:final event):
        final [stored] = await store.append([
          EventDraft(
            eventId: ids.newEventId(),
            caseId: stream,
            profileId: profileId,
            organizationId: device.organizationId,
            deviceId: device.deviceId,
            deviceTime: clock.now(),
            contentVersion: rules.activeVersion,
            payload: event,
          ),
        ]);
        return ConsentRecorded(
          stored,
          event is ConsentWithdrawn
              ? ConsentStatus.withdrawn
              : ConsentStatus.granted,
        );
    }
  }
}
