import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');

// An event from another device, as pull delivers it; `type` can be overridden to one
// this app can't read.
PulledEvent pulled(int serverSeq, {int deviceSeq = 1, String? type}) {
  final event = CaseEvent.create(
    eventId: EventId(
      '01920000-0000-7000-8000-${serverSeq.toString().padLeft(12, '0')}',
    ),
    caseId: caseId,
    profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
    organizationId: const OrganizationId(
      '01920000-0000-7000-8000-0000000000a1',
    ),
    deviceId: const DeviceId('01920000-0000-7000-8000-0000000000d2'),
    deviceSeq: deviceSeq,
    type: CaseEventType.caseOpened,
    deviceTime: DateTime.utc(2026, 9, 28, 7),
    contentVersion: 'fixture-rice@0.1.0',
    payload: const {'crop_id': 'rice', 'union_id': 'u1'},
  );
  return PulledEvent(
    serverSeq: serverSeq,
    json: {
      ...event.toEnvelopeJson(),
      'type': type ?? 'case_opened',
      'server_seq': serverSeq,
      'received_at': '2026-09-28T08:00:00.000Z',
    },
  );
}

PullPage page(
  List<PulledEvent> events, {
  required int next,
  bool more = false,
}) => PullPage(
  events: events,
  nextCursor: next,
  hasMore: more,
  serverTime: DateTime.utc(2026, 9, 28, 8),
);

void main() {
  late InMemoryCaseEventStore store;

  setUp(() => store = InMemoryCaseEventStore());

  test(
    'pages until the server has no more, storing events and moving the cursor',
    () async {
      final gateway = FakePullGateway([
        page([pulled(10)], next: 10, more: true),
        page([pulled(11, deviceSeq: 2)], next: 11),
      ]);

      final outcome = await ApplyPulledEvents(gateway: gateway, store: store)();

      expect(
        outcome,
        isA<PulledUpToDate>()
            .having((o) => o.stored, 'stored', 2)
            .having(
              (o) => o.serverTime,
              'serverTime',
              DateTime.utc(2026, 9, 28, 8),
            ),
      );
      expect(gateway.cursors, [0, 10]);
      expect(await store.pullCursor(), 11);
      expect(await store.eventsFor(caseId), hasLength(2));
      expect(await store.pending(limit: 10), isEmpty);
    },
  );

  test(
    'types this app cannot read are kept raw, and the cursor still moves',
    () async {
      final gateway = FakePullGateway([
        page([
          pulled(10, type: 'crop_photo_graded'),
          pulled(11, deviceSeq: 2, type: 'escalation_responded'),
        ], next: 11),
      ]);

      final outcome = await ApplyPulledEvents(gateway: gateway, store: store)();

      expect(
        outcome,
        isA<PulledUpToDate>().having((o) => o.keptRaw, 'keptRaw', 2),
      );
      expect([for (final r in await store.rawEvents()) r.serverSeq], [10, 11]);
      expect(await store.eventsFor(caseId), isEmpty);
      expect(await store.pullCursor(), 11);
    },
  );

  test(
    'a mixed page stores the readable event and keeps the unreadable one raw',
    () async {
      final gateway = FakePullGateway([
        page([
          pulled(10),
          pulled(11, deviceSeq: 2, type: 'crop_photo_graded'),
        ], next: 11),
      ]);

      final outcome = await ApplyPulledEvents(gateway: gateway, store: store)();

      expect(
        outcome,
        isA<PulledUpToDate>()
            .having((o) => o.stored, 'stored', 1)
            .having((o) => o.keptRaw, 'keptRaw', 1),
      );
      expect(await store.eventsFor(caseId), hasLength(1));
      expect([for (final r in await store.rawEvents()) r.serverSeq], [11]);
      expect(await store.pullCursor(), 11);
    },
  );

  test('a failed pull reports it and keeps the cursor', () async {
    final gateway = FakePullGateway([])..failure = const SyncFailure('offline');

    final outcome = await ApplyPulledEvents(gateway: gateway, store: store)();

    expect(outcome, isA<PullUnavailable>());
    expect(await store.pullCursor(), 0);
  });

  test('retryRaw promotes raw events this version can read', () async {
    await store.applyPage(events: const [], raw: [pulled(10)], nextCursor: 10);

    final promoted = await ApplyPulledEvents(
      gateway: FakePullGateway([]),
      store: store,
    ).retryRaw();

    expect(promoted, 1);
    expect(await store.rawEvents(), isEmpty);
    expect(await store.eventsFor(caseId), hasLength(1));
  });
}
