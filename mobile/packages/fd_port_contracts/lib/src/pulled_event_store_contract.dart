import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import 'case_event_store_contract.dart';

typedef PulledUnderTest = ({
  CaseEventStore store,
  EventOutbox outbox,
  PulledEventStore pulled,
});

const _otherDevice = DeviceId('01920000-0000-7000-8000-0000000000d2');

// An event another device wrote, as pull delivers it.
CaseEvent contractForeignEvent(
  CaseId caseId,
  int deviceSeq,
) => CaseEvent.create(
  eventId: EventId(
    '01920000-0000-7000-8000-0000000f${deviceSeq.toString().padLeft(4, '0')}',
  ),
  caseId: caseId,
  profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
  organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: _otherDevice,
  deviceSeq: deviceSeq,
  type: CaseEventType.evidenceAdded,
  deviceTime: DateTime.utc(2026, 9, 28, 7),
  contentVersion: 'fixture-rice@0.1.0',
  payload: const {'evidence_type': 'leaf_closeup'},
);

PulledEvent _raw(int serverSeq) => PulledEvent(
  serverSeq: serverSeq,
  json: {
    'event_id': 'x$serverSeq',
    'type': 'crop_photo_graded',
    'server_seq': serverSeq,
  },
);

void pulledEventStoreContract(
  String name,
  Future<PulledUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the PulledEventStore contract', () {
    late PulledUnderTest s;

    setUp(() async => s = await create());
    if (dispose != null) tearDown(dispose);

    List<EventId> ids(List<CaseEvent> events) => [
      for (final e in events) e.eventId,
    ];

    test('a new store pulls from cursor 0', () async {
      expect(await s.pulled.pullCursor(), 0);
    });

    test(
      'pulled events join their case by server_seq and are never pending',
      () async {
        final [own] = await s.store.append([
          contractDraft(
            contractCaseA,
            const CaseOpened(cropId: 'rice', unionId: 'u1'),
          ),
        ]);
        final first = contractForeignEvent(contractCaseA, 1);
        final second = contractForeignEvent(contractCaseA, 2);

        await s.pulled.applyPage(
          events: [(second, 11), (first, 10)],
          raw: const [],
          nextCursor: 11,
        );

        expect(ids(await s.store.eventsFor(contractCaseA)), [
          first.eventId,
          second.eventId,
          own.eventId,
        ]);
        expect(ids(await s.outbox.pending(limit: 10)), [own.eventId]);
        expect(await s.pulled.pullCursor(), 11);
      },
    );

    test('applying the same page twice stores each event once', () async {
      final event = contractForeignEvent(contractCaseA, 1);

      for (var i = 0; i < 2; i++) {
        await s.pulled.applyPage(
          events: [(event, 10)],
          raw: const [],
          nextCursor: 10,
        );
      }

      expect(await s.store.eventsFor(contractCaseA), hasLength(1));
    });

    test(
      'raw events are kept oldest first and the cursor still moves',
      () async {
        await s.pulled.applyPage(
          events: const [],
          raw: [_raw(13), _raw(12)],
          nextCursor: 13,
        );

        expect(
          [for (final r in await s.pulled.rawEvents()) r.serverSeq],
          [12, 13],
        );
        expect(await s.pulled.pullCursor(), 13);
      },
    );

    test('promoteRaw moves an event from raw into its case', () async {
      final event = contractForeignEvent(contractCaseA, 1);
      await s.pulled.applyPage(
        events: const [],
        raw: [PulledEvent(serverSeq: 10, json: event.toEnvelopeJson())],
        nextCursor: 10,
      );

      await s.pulled.promoteRaw([(event, 10)]);

      expect(await s.pulled.rawEvents(), isEmpty);
      expect(ids(await s.store.eventsFor(contractCaseA)), [event.eventId]);
    });
  });
}
