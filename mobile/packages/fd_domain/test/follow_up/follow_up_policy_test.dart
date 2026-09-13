import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

var _seq = 0;

CaseEvent event(String caseSuffix, CasePayload payload) => CaseEvent.create(
  eventId: EventId(
    '01920000-0000-7000-8000-${(++_seq).toString().padLeft(12, '0')}',
  ),
  caseId: CaseId('01920000-0000-7000-8000-0000000000$caseSuffix'),
  profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
  organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: const DeviceId('01920000-0000-7000-8000-0000000000d1'),
  deviceSeq: _seq,
  type: payload.type,
  deviceTime: DateTime.utc(2026, 10, 5, 8),
  contentVersion: 'fixture-rice@0.1.0',
  payload: payload.toJson(),
);

FollowUpScheduled dueOn(int day) => FollowUpScheduled(
  treatmentId: 'blb_standard',
  dueOn: DateTime.utc(2026, 10, day),
);

void main() {
  test('a follow-up is due from the start of its day in Dhaka', () {
    final cases = FollowUpPolicy.fromEvents([event('c1', dueOn(8))]);

    // 23:59 on 7 October in Dhaka, then midnight on the 8th.
    expect(
      FollowUpPolicy.due(cases, DateTime.utc(2026, 10, 7, 17, 59)),
      isEmpty,
    );
    expect(
      [
        for (final c in FollowUpPolicy.due(
          cases,
          DateTime.utc(2026, 10, 7, 18),
        ))
          c.caseId,
      ],
      [const CaseId('01920000-0000-7000-8000-0000000000c1')],
    );
  });

  test('an answered or closed follow-up is never due', () {
    final answered = FollowUpPolicy.fromEvents([
      event('c1', dueOn(8)),
      event(
        'c1',
        const OutcomeRecorded(
          outcome: Outcome.worse,
          treatmentId: 'blb_standard',
        ),
      ),
    ]);
    final closed = FollowUpPolicy.fromEvents([
      event('c2', dueOn(8)),
      event('c2', const CaseClosed()),
    ]);
    final later = DateTime.utc(2026, 10, 20);

    expect(FollowUpPolicy.due(answered, later), isEmpty);
    expect(FollowUpPolicy.due(closed, later), isEmpty);
    expect(
      FollowUpPolicy.reminders([
        ...answered,
        ...closed,
      ], DateTime.utc(2026, 10, 5)),
      isEmpty,
    );
  });

  test(
    '09:00 in Dhaka on the day, one reminder two days later, then quiet',
    () {
      final cases = FollowUpPolicy.fromEvents([event('c1', dueOn(8))]);

      expect(
        [
          for (final r in FollowUpPolicy.reminders(
            cases,
            DateTime.utc(2026, 10, 5),
          ))
            r.at,
        ],
        [DateTime.utc(2026, 10, 8, 3), DateTime.utc(2026, 10, 10, 3)],
      );
    },
  );

  test(
    'a time already past is not scheduled again, but the card stays (F5)',
    () {
      final cases = FollowUpPolicy.fromEvents([event('c1', dueOn(8))]);

      expect(
        [
          for (final r in FollowUpPolicy.reminders(
            cases,
            DateTime.utc(2026, 10, 9),
          ))
            r.at,
        ],
        [DateTime.utc(2026, 10, 10, 3)],
      );
      expect(
        FollowUpPolicy.reminders(cases, DateTime.utc(2026, 10, 11)),
        isEmpty,
      );
      expect(
        FollowUpPolicy.due(cases, DateTime.utc(2026, 10, 11)),
        hasLength(1),
      );
    },
  );

  test('notification ids are stable, distinct, and fit in 31 bits (F7)', () {
    const a = CaseId('01920000-0000-7000-8000-0000000000c1');
    const b = CaseId('01920000-0000-7000-8000-0000000000c2');
    final ids = {
      FollowUpPolicy.notificationId(a, 0),
      FollowUpPolicy.notificationId(a, 1),
      FollowUpPolicy.notificationId(b, 0),
      FollowUpPolicy.notificationId(b, 1),
    };

    expect(ids, hasLength(4));
    expect(
      FollowUpPolicy.notificationId(a, 0),
      FollowUpPolicy.notificationId(a, 0),
    );
    expect(ids, everyElement(inInclusiveRange(0, (1 << 31) - 1)));
  });

  test('the earliest follow-up comes first', () {
    final cases = FollowUpPolicy.fromEvents([
      event('c2', dueOn(9)),
      event('c1', dueOn(8)),
    ]);

    expect([for (final c in cases) c.dueOn.day], [8, 9]);
    expect(cases.first.treatmentId, 'blb_standard');
    expect(cases.first.contentVersion, 'fixture-rice@0.1.0');
  });
}
