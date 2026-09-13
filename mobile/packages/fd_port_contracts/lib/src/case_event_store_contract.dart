import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

typedef StoreUnderTest = ({CaseEventStore store, EventOutbox outbox});

const contractCaseA = CaseId('01920000-0000-7000-8000-0000000000c1');
const contractCaseB = CaseId('01920000-0000-7000-8000-0000000000c2');
const _profile = ProfileId('01920000-0000-7000-8000-0000000000f1');
const _device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const _opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const _leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);
final _followUp = FollowUpScheduled(
  treatmentId: 'blb_standard',
  dueOn: DateTime.utc(2026, 10, 1),
);
const _closed = CaseClosed();

var _nextId = 0;

EventDraft contractDraft(
  CaseId caseId,
  CasePayload payload, {
  String? mediaPath,
}) => EventDraft(
  eventId: EventId(
    '01920000-0000-7000-8000-${(++_nextId).toString().padLeft(12, '0')}',
  ),
  caseId: caseId,
  profileId: _profile,
  organizationId: _device.organizationId,
  deviceId: _device.deviceId,
  deviceTime: DateTime.utc(2026, 9, 28, 8),
  contentVersion: 'fixture-rice@0.1.0',
  modelVersion: 'placeholder-0.1.0',
  payload: payload,
  mediaPath: mediaPath,
);

// Every CaseEventStore + EventOutbox implementation must pass this, the in-memory
// fake included, so the fake can't drift from the real adapter.
void caseEventStoreContract(
  String name,
  Future<StoreUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the CaseEventStore + EventOutbox contract', () {
    late CaseEventStore store;
    late EventOutbox outbox;

    setUp(() async {
      final s = await create();
      store = s.store;
      outbox = s.outbox;
    });
    if (dispose != null) tearDown(dispose);

    test('append numbers device_seq from 1, continuing across calls', () async {
      final first = await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf),
      ]);
      final second = await store.append([
        contractDraft(contractCaseB, _opened),
      ]);

      expect(
        [
          for (final e in [...first, ...second]) e.deviceSeq,
        ],
        [1, 2, 3],
      );
    });

    test('a stored event reads back with the same envelope and hash', () async {
      final [stored] = await store.append([
        contractDraft(contractCaseA, _opened),
      ]);

      final [read] = await store.eventsFor(contractCaseA);

      expect(read.toEnvelopeJson(), stored.toEnvelopeJson());
    });

    test('eventsFor returns only that case, in device_seq order', () async {
      await store.append([contractDraft(contractCaseA, _opened)]);
      await store.append([contractDraft(contractCaseB, _opened)]);
      await store.append([contractDraft(contractCaseA, _leaf)]);

      final events = await store.eventsFor(contractCaseA);

      expect([for (final e in events) e.deviceSeq], [1, 3]);
      expect(events.every((e) => e.caseId == contractCaseA), isTrue);
    });

    test(
      'appended events are pending, oldest first, up to the limit',
      () async {
        await store.append([
          contractDraft(contractCaseA, _opened),
          contractDraft(contractCaseA, _leaf),
          contractDraft(contractCaseB, _opened),
        ]);

        final pending = await outbox.pending(limit: 2);

        expect([for (final e in pending) e.deviceSeq], [1, 2]);
      },
    );

    test('accepted events leave the outbox and stay in their case', () async {
      final events = await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf),
      ]);

      await outbox.markAccepted([
        for (final (i, e) in events.indexed)
          AcceptedEvent(
            eventId: e.eventId,
            serverSeq: 40 + i,
            duplicate: false,
          ),
      ]);

      expect(await outbox.pending(limit: 10), isEmpty);
      expect(
        [for (final e in await store.eventsFor(contractCaseA)) e.eventId],
        [for (final e in events) e.eventId],
      );
    });

    test(
      'dead-lettered events leave the outbox and stay in their case',
      () async {
        final [opened, leaf] = await store.append([
          contractDraft(contractCaseA, _opened),
          contractDraft(contractCaseA, _leaf),
        ]);

        await outbox.deadLetter([
          RejectedEvent(
            eventId: leaf.eventId,
            reason: 'conflict',
            retryable: false,
          ),
        ]);

        expect(
          [for (final e in await outbox.pending(limit: 10)) e.eventId],
          [opened.eventId],
        );
        expect(await store.eventsFor(contractCaseA), hasLength(2));
      },
    );

    test(
      'eventsOfTypes finds those types in every case, in device_seq order',
      () async {
        await store.append([
          contractDraft(contractCaseA, _opened),
          contractDraft(contractCaseA, _followUp),
        ]);
        await store.append([
          contractDraft(contractCaseB, _opened),
          contractDraft(contractCaseB, _followUp),
          contractDraft(contractCaseB, _closed),
        ]);

        final events = await store.eventsOfTypes({
          CaseEventType.followUpScheduled,
          CaseEventType.caseClosed,
        });

        expect(
          [for (final e in events) (e.caseId, e.type, e.deviceSeq)],
          [
            (contractCaseA, CaseEventType.followUpScheduled, 2),
            (contractCaseB, CaseEventType.followUpScheduled, 4),
            (contractCaseB, CaseEventType.caseClosed, 5),
          ],
        );
        expect(events.first.payload, _followUp.toJson());
      },
    );

    test('eventsOfTypes with no types finds nothing', () async {
      await store.append([contractDraft(contractCaseA, _opened)]);

      expect(await store.eventsOfTypes({}), isEmpty);
    });

    test('a deferred event leaves pending until its retry time', () async {
      final [opened, leaf] = await store.append([
        contractDraft(contractCaseA, _opened),
        contractDraft(contractCaseA, _leaf),
      ]);

      await outbox.defer([_claimed(opened.eventId)], const Duration(hours: 6));

      expect(
        [for (final e in await outbox.pending(limit: 10)) e.eventId],
        [leaf.eventId],
      );
    });

    test(
      'a deferred event whose time has come is pending again, in device_seq order',
      () async {
        final [opened, leaf] = await store.append([
          contractDraft(contractCaseA, _opened),
          contractDraft(contractCaseA, _leaf),
        ]);

        await outbox.defer([_claimed(opened.eventId)], Duration.zero);

        expect(
          [for (final e in await outbox.pending(limit: 10)) e.eventId],
          [opened.eventId, leaf.eventId],
        );
      },
    );
  });
}

RejectedEvent _claimed(EventId eventId) =>
    RejectedEvent(eventId: eventId, reason: 'profile_claimed', retryable: true);
