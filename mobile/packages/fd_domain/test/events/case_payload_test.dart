import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

CaseEvent event(CaseEventType type, Map<String, Object?> payload) =>
    CaseEvent.create(
      eventId: const EventId('01920000-0000-7000-8000-000000000009'),
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c1'),
      profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
      organizationId: const OrganizationId(
        '01920000-0000-7000-8000-0000000000a1',
      ),
      deviceId: const DeviceId('01920000-0000-7000-8000-0000000000d1'),
      deviceSeq: 9,
      type: type,
      deviceTime: DateTime.utc(2026, 9, 10, 8),
      contentVersion: 'fixture-rice@0.1.0',
      payload: payload,
    );

void main() {
  const codec = EventCodec();

  test('evidence_requested decodes to its provisional typed payload', () {
    expect(
      codec.decode(
        event(CaseEventType.evidenceRequested, {
          'evidence_type': 'lesion_margin',
        }),
      ),
      const EvidenceRequested(evidenceType: EvidenceType.lesionMargin),
    );
  });

  test('an unknown evidence type in a payload is a format error', () {
    expect(
      () => codec.decode(
        event(CaseEventType.evidenceAdded, {'evidence_type': 'selfie'}),
      ),
      throwsFormatException,
    );
  });

  test('case_closed decodes to its provisional typed payload', () {
    expect(
      codec.decode(event(CaseEventType.caseClosed, {})),
      const CaseClosed(),
    );
  });

  test('every typed payload names the event type it belongs to', () {
    const payloads = <CasePayload>[
      CaseOpened(cropId: 'rice', unionId: 'u1'),
      EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
      EvidenceRequested(evidenceType: EvidenceType.lesionMargin),
      CaseClosed(),
    ];
    for (final payload in payloads) {
      expect(codec.decode(event(payload.type, payload.toJson())), payload);
    }
  });
}
