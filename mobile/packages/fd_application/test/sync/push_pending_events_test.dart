import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const pack = 'fixture-rice@0.1.0';

void main() {
  late InMemoryCaseEventStore store;
  late HandleCaseCommand handle;

  setUp(() {
    store = InMemoryCaseEventStore();
    handle = HandleCaseCommand(
      store: store,
      rules: FakeAgronomyRules(activeVersion: pack, packs: {pack: CaseRules()}),
      models: InMemoryModelRegistry(
        activeVersion: 'placeholder-0.1.0',
        installed: {},
      ),
      clock: FixedClock(DateTime.utc(2026, 9, 10, 8)),
      ids: SequentialIds(),
      device: device,
    );
  });

  // Distinct evidence types: the evidence loop's F1 rule dedupes a repeated ask for
  // the same still-outstanding photo, so each seeded ask names a different one.
  const askTypes = [
    EvidenceType.lesionMargin,
    EvidenceType.wholePlant,
    EvidenceType.leafUnderside,
    EvidenceType.stemBase,
  ];

  // Opens a case and asks for extra evidence, leaving 1 + asks events pending.
  Future<List<CaseEvent>> seed({int asks = 0}) async {
    await handle(
      caseId: caseId,
      profileId: profileId,
      command: const OpenCase(cropId: 'rice', unionId: 'u1'),
    );
    for (var i = 0; i < asks; i++) {
      await handle(
        caseId: caseId,
        profileId: profileId,
        command: RequestEvidence(evidenceType: askTypes[i]),
      );
    }
    return store.all;
  }

  PushPendingEvents pusher(FakeSyncGateway gateway, {int batchSize = 200}) =>
      PushPendingEvents(
        outbox: store,
        gateway: gateway,
        device: device,
        batchSize: batchSize,
      );

  test('with nothing pending there is no push', () async {
    final gateway = FakeSyncGateway(acceptAll);

    expect(await pusher(gateway)(), isA<NothingToPush>());
    expect(gateway.calls, isEmpty);
  });

  test(
    'pending events go oldest first, and accepted ones leave the outbox',
    () async {
      final events = await seed(asks: 2);
      final gateway = FakeSyncGateway(acceptAll);

      final outcome = await pusher(gateway)();

      expect(outcome, isA<Pushed>().having((p) => p.accepted, 'accepted', 3));
      expect(gateway.calls.single.deviceId, device.deviceId);
      expect(
        [for (final e in gateway.calls.single.events) e.deviceSeq],
        [1, 2, 3],
      );
      expect(await store.pending(limit: 200), isEmpty);
      expect(store.serverSeqOf(events.first.eventId), 1);
    },
  );

  test(
    'a permanent rejection is dead-lettered and never blocks the outbox',
    () async {
      final events = await seed(asks: 1);
      final gateway = FakeSyncGateway(
        (sent) => PushResult(
          accepted: [
            AcceptedEvent(
              eventId: sent.first.eventId,
              serverSeq: 7,
              duplicate: false,
            ),
          ],
          rejected: [
            RejectedEvent(
              eventId: sent.last.eventId,
              reason: 'conflict',
              retryable: false,
            ),
          ],
        ),
      );

      final outcome = await pusher(gateway)();

      expect(
        outcome,
        isA<Pushed>()
            .having((p) => p.accepted, 'accepted', 1)
            .having((p) => p.deadLettered, 'deadLettered', 1),
      );
      expect(await store.pending(limit: 200), isEmpty);
      expect(store.deadLettered.single.eventId, events.last.eventId);
    },
  );

  test('a retryable rejection stays pending for the next push', () async {
    final events = await seed(asks: 1);
    final gateway = FakeSyncGateway(
      (sent) => PushResult(
        accepted: [
          AcceptedEvent(
            eventId: sent.first.eventId,
            serverSeq: 7,
            duplicate: false,
          ),
        ],
        rejected: [
          RejectedEvent(
            eventId: sent.last.eventId,
            reason: 'invalid',
            retryable: true,
          ),
        ],
      ),
    );

    final outcome = await pusher(gateway)();

    expect(outcome, isA<Pushed>().having((p) => p.retryLater, 'retryLater', 1));
    expect(
      [for (final e in await store.pending(limit: 200)) e.eventId],
      [events.last.eventId],
    );
  });

  test('a failed push keeps every event pending', () async {
    await seed(asks: 1);
    final gateway = FakeSyncGateway((_) => throw const SyncFailure('offline'));

    final outcome = await pusher(gateway)();

    expect(
      outcome,
      isA<SyncUnavailable>().having(
        (o) => o.message,
        'message',
        contains('offline'),
      ),
    );
    expect(await store.pending(limit: 200), hasLength(2));
  });

  test('one push carries at most batchSize events', () async {
    await seed(asks: 2);
    final gateway = FakeSyncGateway(acceptAll);

    await pusher(gateway, batchSize: 2)();

    expect(gateway.calls.single.events, hasLength(2));
    expect(await store.pending(limit: 200), hasLength(1));
  });
}
