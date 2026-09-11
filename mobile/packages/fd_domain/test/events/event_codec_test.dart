import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

CaseEvent fixtureEvent(String name) => CaseEvent.fromJson(
  jsonDecode(
        File(
          '../../../contracts/fixtures/v1/events/valid/$name',
        ).readAsStringSync(),
      )
      as Map<String, Object?>,
);

CaseEvent withPayload(
  CaseEventType type,
  Map<String, Object?> payload, {
  int schemaVersion = 1,
}) {
  final base = fixtureEvent('case_opened.json');
  return CaseEvent(
    eventId: base.eventId,
    caseId: base.caseId,
    profileId: base.profileId,
    organizationId: base.organizationId,
    deviceId: base.deviceId,
    deviceSeq: base.deviceSeq,
    type: type,
    schemaVersion: schemaVersion,
    deviceTime: base.deviceTime,
    contentVersion: base.contentVersion,
    payload: payload,
    payloadSha256: canonicalSha256(payload),
  );
}

void main() {
  const codec = EventCodec();

  test('case_opened decodes to its typed payload', () {
    expect(
      codec.decode(fixtureEvent('case_opened.json')),
      const CaseOpened(cropId: 'rice', unionId: 'fixture-union'),
    );
  });

  test('evidence_added decodes to its typed payload', () {
    expect(
      codec.decode(fixtureEvent('evidence_added.json')),
      const EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
    );
  });

  test('typed payloads serialise back to the contract payload and hash', () {
    for (final name in ['case_opened.json', 'evidence_added.json']) {
      final event = fixtureEvent(name);
      expect(
        canonicalSha256(codec.decode(event).toJson()),
        event.payloadSha256,
      );
    }
  });

  test('a type without a frozen payload schema decodes untyped', () {
    final payload = codec.decode(
      withPayload(CaseEventType.actionTaken, {'step': 1}),
    );
    expect(
      payload,
      isA<UntypedPayload>()
          .having((p) => p.type, 'type', CaseEventType.actionTaken)
          .having((p) => p.fields, 'fields', {'step': 1}),
    );
  });

  test('a typed payload with a missing field is a format error', () {
    expect(
      () => codec.decode(
        withPayload(CaseEventType.caseOpened, {'crop_id': 'rice'}),
      ),
      throwsFormatException,
    );
  });

  test('an older schema version is upcast before decoding', () {
    final codecV2 = EventCodec(
      currentSchemaVersion: 2,
      upcasters: {
        (CaseEventType.caseOpened, 1): (p) => {
          'crop_id': p['crop_id'],
          'union_id': p['union'],
        },
      },
    );
    expect(
      codecV2.decode(
        withPayload(CaseEventType.caseOpened, {
          'crop_id': 'rice',
          'union': 'u1',
        }),
      ),
      const CaseOpened(cropId: 'rice', unionId: 'u1'),
    );
  });

  test('upcasting never changes the stored envelope payload', () {
    final codecV2 = EventCodec(
      currentSchemaVersion: 2,
      upcasters: {
        (CaseEventType.caseOpened, 1): (p) =>
            p..['union_id'] = p.remove('union'),
      },
    );
    final event = withPayload(CaseEventType.caseOpened, {
      'crop_id': 'rice',
      'union': 'u1',
    });

    codecV2.decode(event);

    expect(event.payload, {'crop_id': 'rice', 'union': 'u1'});
    expect(canonicalSha256(event.payload), event.payloadSha256);
  });

  test('a missing upcaster is a programming error', () {
    const codecV2 = EventCodec(currentSchemaVersion: 2);
    expect(
      () => codecV2.decode(fixtureEvent('case_opened.json')),
      throwsStateError,
    );
  });

  test('a schema version newer than this app is a format error', () {
    final newer = withPayload(CaseEventType.caseOpened, {
      'crop_id': 'rice',
      'union_id': 'u1',
    }, schemaVersion: 2);
    expect(() => codec.decode(newer), throwsFormatException);
  });

  test('consent fixtures decode to typed payloads', () {
    CaseEvent fixture(String name) => CaseEvent.fromJson(
      jsonDecode(
            File(
              '../../../contracts/fixtures/v1/events/valid/$name.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>,
    );

    expect(
      const EventCodec().decode(fixture('consent_granted')),
      const ConsentGranted(consentTextVersion: 'bn-2026-09-v1'),
    );
    expect(
      const EventCodec().decode(fixture('consent_withdrawn')),
      const ConsentWithdrawn(),
    );
  });
}
