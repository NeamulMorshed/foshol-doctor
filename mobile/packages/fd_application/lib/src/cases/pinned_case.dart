import 'package:fd_domain/fd_domain.dart';

import '../shared/device_context.dart';
import 'ports/case_event_store.dart';

// A case's state and the content and model versions it opened with. Every later
// decision in the case uses them (plan §3.2). A case not opened yet takes the active
// versions.
final class PinnedCase {
  const PinnedCase._({
    required this.state,
    required this.contentVersion,
    required this.modelVersion,
    required this.opening,
  });

  static Future<PinnedCase> load({
    required CaseEventStore store,
    required EventCodec codec,
    required CaseId caseId,
    required String activeContentVersion,
    required String activeModelVersion,
  }) async {
    final events = await store.eventsFor(caseId);
    final payloads = [for (final e in events) codec.decode(e)];
    final opened = events.indexWhere((e) => e.type == CaseEventType.caseOpened);
    return PinnedCase._(
      state: CaseDecider.replay(payloads),
      contentVersion: opened < 0
          ? activeContentVersion
          : events[opened].contentVersion,
      modelVersion: opened < 0
          ? activeModelVersion
          : events[opened].modelVersion ?? activeModelVersion,
      opening: opened < 0 ? null : payloads[opened] as CaseOpened,
    );
  }

  final CaseState state;
  final String contentVersion;
  final String modelVersion;
  final CaseOpened? opening;

  EventDraft draft({
    required EventId eventId,
    required CaseId caseId,
    required ProfileId profileId,
    required DeviceContext device,
    required DateTime deviceTime,
    required CasePayload payload,
    String? mediaPath,
  }) => EventDraft(
    eventId: eventId,
    caseId: caseId,
    profileId: profileId,
    organizationId: device.organizationId,
    deviceId: device.deviceId,
    deviceTime: deviceTime,
    contentVersion: contentVersion,
    modelVersion: modelVersion,
    payload: payload,
    mediaPath: mediaPath,
  );
}
