import 'package:fd_domain/fd_domain.dart';

import '../../cases/ports/case_event_store.dart';
import '../../shared/ports/clock.dart';

// The events the follow-up projection reads.
const followUpEventTypes = {
  CaseEventType.followUpScheduled,
  CaseEventType.outcomeRecorded,
  CaseEventType.caseClosed,
};

// This farmer's follow-ups whose day has come: the Home card (flows §10).
final class DueFollowUps {
  const DueFollowUps({
    required this.store,
    required this.clock,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final Clock clock;
  final EventCodec codec;

  Future<List<FollowUpCase>> call(ProfileId profileId) async =>
      FollowUpPolicy.due([
        for (final c in FollowUpPolicy.fromEvents(
          await store.eventsOfTypes(followUpEventTypes),
          codec: codec,
        ))
          if (c.profileId == profileId) c,
      ], clock.now());
}
