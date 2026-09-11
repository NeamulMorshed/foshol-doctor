import 'package:fd_domain/fd_domain.dart';

import '../../content/ports/agronomy_rules.dart';
import '../../diagnosis/ports/model_registry.dart';
import '../../shared/device_context.dart';
import '../../shared/ports/clock.dart';
import '../../shared/ports/id_generator.dart';
import '../pinned_case.dart';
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
    required this.models,
    required this.clock,
    required this.ids,
    required this.device,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final AgronomyRules rules;
  final ModelRegistry models;
  final Clock clock;
  final IdGenerator ids;
  final DeviceContext device;
  final EventCodec codec;

  Future<CaseOutcome> call({
    required CaseId caseId,
    required ProfileId profileId,
    required CaseCommand command,
  }) async {
    final pinned = await PinnedCase.load(
      store: store,
      codec: codec,
      caseId: caseId,
      activeContentVersion: rules.activeVersion,
      activeModelVersion: models.activeVersion,
    );
    final caseRules = await rules.forVersion(pinned.contentVersion);
    if (caseRules == null) return ContentPackMissing(pinned.contentVersion);

    return switch (CaseDecider.decide(command, pinned.state, caseRules)) {
      CaseRejected(:final reason) => CaseCommandRejected(reason),
      CaseAccepted(:final events) => CaseUpdated(
        await store.append([
          for (final payload in events)
            pinned.draft(
              eventId: ids.newEventId(),
              caseId: caseId,
              profileId: profileId,
              device: device,
              deviceTime: clock.now(),
              payload: payload,
            ),
        ]),
      ),
    };
  }
}
