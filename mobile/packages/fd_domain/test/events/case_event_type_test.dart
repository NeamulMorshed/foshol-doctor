import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('device-authored types are exactly the envelope contract enum', () {
    final schema =
        jsonDecode(
              File(
                '../../../contracts/events/v1/event-envelope.schema.json',
              ).readAsStringSync(),
            )
            as Map<String, Object?>;
    final properties = schema['properties']! as Map<String, Object?>;
    final contractTypes = ((properties['type']! as Map)['enum']! as List)
        .cast<String>()
        .toSet();

    expect({
      for (final type in CaseEventType.values)
        if (type.deviceAuthored) type.wire,
    }, contractTypes);
  });

  test('server-authored types are the six of plan §4.2', () {
    expect(
      {
        for (final type in CaseEventType.values)
          if (!type.deviceAuthored) type.wire,
      },
      {
        'escalation_responded',
        'diagnosis_overridden',
        'chemical_step_confirmed',
        'visit_scheduled',
        'escalation_reassigned',
        'follow_up_rescheduled',
      },
    );
  });

  test('every type round-trips through its wire name', () {
    for (final type in CaseEventType.values) {
      expect(CaseEventType.fromWire(type.wire), type);
    }
  });

  test('an unknown wire name is a format error', () {
    expect(
      () => CaseEventType.fromWire('case_teleported'),
      throwsFormatException,
    );
  });
}
