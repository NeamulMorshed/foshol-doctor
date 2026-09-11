import 'package:fd_domain/fd_domain.dart';

import '../../content/ports/agronomy_rules.dart';
import '../../shared/device_context.dart';
import '../../shared/ports/clock.dart';
import '../../shared/ports/id_generator.dart';
import '../ports/case_event_store.dart';

sealed class CaseOutcome {
  const CaseOutcome();
}

final class CaseUpdated extends CaseOutcome {
  const CaseUpdated(this.events);

  final List<CaseEvent> events;
}

final class CaseCommandRejected extends CaseOutcome {
  const CaseCommandRejected(this.reason);

  final CaseRejection reason;
}

final class ContentPackMissing extends CaseOutcome {
  const ContentPackMissing(this.contentVersion);

  final String contentVersion;
}

final class HandleCaseCommand {
  const HandleCaseCommand({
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

  Future<CaseOutcome> call({
    required CaseId caseId,
    required ProfileId profileId,
    required CaseCommand command,
  }) async {
    final history = await store.eventsFor(caseId);
    // A case stays on the content pack it opened with (plan §3.2).
    final contentVersion = history.isEmpty
        ? rules.activeVersion
        : history
              .firstWhere((e) => e.type == CaseEventType.caseOpened)
              .contentVersion;
    final caseRules = await rules.forVersion(contentVersion);
    if (caseRules == null) return ContentPackMissing(contentVersion);

    final state = CaseDecider.replay(history.map(codec.decode));
    return switch (CaseDecider.decide(command, state, caseRules)) {
      CaseRejected(:final reason) => CaseCommandRejected(reason),
      CaseAccepted(:final events) => CaseUpdated(
        await store.append([
          for (final payload in events)
            EventDraft(
              eventId: ids.newEventId(),
              caseId: caseId,
              profileId: profileId,
              organizationId: device.organizationId,
              deviceId: device.deviceId,
              deviceTime: clock.now(),
              contentVersion: contentVersion,
              payload: payload,
            ),
        ]),
      ),
    };
  }
}
