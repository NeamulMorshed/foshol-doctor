import 'package:fd_domain/fd_domain.dart';

// An event the use case has decided on, before the store gives it a device_seq.
final class EventDraft {
  const EventDraft({
    required this.eventId,
    required this.caseId,
    required this.profileId,
    required this.organizationId,
    required this.deviceId,
    required this.deviceTime,
    required this.contentVersion,
    required this.payload,
    this.modelVersion,
    this.mediaPath,
  });

  final EventId eventId;
  final CaseId caseId;
  final ProfileId profileId;
  final OrganizationId organizationId;
  final DeviceId deviceId;
  final DateTime deviceTime;
  final String contentVersion;
  final String? modelVersion;
  final CasePayload payload;

  // A local file this event refers to (the photo of an evidence_added). The store queues
  // it for upload in the same transaction as the event (decision P1a-9).
  final String? mediaPath;

  // Adapters call this inside the transaction that allocates device_seq.
  CaseEvent toEvent({required int deviceSeq}) => CaseEvent.create(
    eventId: eventId,
    caseId: caseId,
    profileId: profileId,
    organizationId: organizationId,
    deviceId: deviceId,
    deviceSeq: deviceSeq,
    type: payload.type,
    deviceTime: deviceTime,
    contentVersion: contentVersion,
    modelVersion: modelVersion,
    payload: payload.toJson(),
  );
}

abstract interface class CaseEventStore {
  // A case's events in projection order (orderForProjection).
  Future<List<CaseEvent>> eventsFor(CaseId caseId);

  // Assigns device_seq and writes the events and their outbox rows in one
  // transaction. Returns the stored events in order.
  Future<List<CaseEvent>> append(List<EventDraft> drafts);

  // Events of these types from every case, in projection order: the follow-up
  // projection's input (plan §3.2; phase-2b decision P2b-16).
  Future<List<CaseEvent>> eventsOfTypes(Set<CaseEventType> types);
}
