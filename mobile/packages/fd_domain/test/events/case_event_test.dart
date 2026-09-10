import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

Map<String, Object?> fixture(String name) =>
    jsonDecode(
          File(
            '../../../contracts/fixtures/v1/events/valid/$name',
          ).readAsStringSync(),
        )
        as Map<String, Object?>;

void main() {
  for (final name in ['case_opened.json', 'evidence_added.json']) {
    test('$name round-trips through CaseEvent unchanged', () {
      final json = fixture(name);
      expect(CaseEvent.fromJson(json).toEnvelopeJson(), equals(json));
    });

    test('$name carries the canonical hash of its payload', () {
      final json = fixture(name);
      expect(
        canonicalSha256(json['payload']! as Map<String, Object?>),
        json['payload_sha256'],
      );
    });
  }

  test(
    'create() computes the payload hash and matches the contract fixture',
    () {
      final json = fixture('case_opened.json');
      final event = CaseEvent.create(
        eventId: EventId(json['event_id']! as String),
        caseId: CaseId(json['case_id']! as String),
        profileId: ProfileId(json['profile_id']! as String),
        organizationId: OrganizationId(json['organization_id']! as String),
        deviceId: DeviceId(json['device_id']! as String),
        deviceSeq: 1,
        type: CaseEventType.caseOpened,
        deviceTime: DateTime.utc(2026, 9, 10, 8),
        contentVersion: 'fixture-rice@0.1.0',
        payload: {'union_id': 'fixture-union', 'crop_id': 'rice'},
      );
      expect(event.toEnvelopeJson(), equals(json));
    },
  );

  test('device_time is emitted in UTC with millisecond precision', () {
    final event = CaseEvent.fromJson({
      ...fixture('case_opened.json'),
      'device_time': '2026-09-10T14:00:00.123456+06:00',
    });
    expect(event.toEnvelopeJson()['device_time'], '2026-09-10T08:00:00.123Z');
  });

  test('rejects an unknown type as a format error', () {
    expect(
      () => CaseEvent.fromJson({
        ...fixture('case_opened.json'),
        'type': 'case_teleported',
      }),
      throwsFormatException,
    );
  });

  test('rejects a server-authored type', () {
    expect(
      () => CaseEvent.fromJson({
        ...fixture('case_opened.json'),
        'type': 'escalation_responded',
      }),
      throwsArgumentError,
    );
  });

  test('rejects a device_seq below 1', () {
    expect(
      () =>
          CaseEvent.fromJson({...fixture('case_opened.json'), 'device_seq': 0}),
      throwsArgumentError,
    );
  });
}
