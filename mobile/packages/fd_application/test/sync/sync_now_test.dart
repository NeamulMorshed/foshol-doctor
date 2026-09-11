import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);

void main() {
  late InMemoryCaseEventStore store;
  late SequentialIds ids;

  setUp(() {
    store = InMemoryCaseEventStore();
    ids = SequentialIds();
  });

  Future<void> seed({required int events, required int photos}) async {
    await store.append([
      for (var i = 0; i < events; i++)
        EventDraft(
          eventId: ids.newEventId(),
          caseId: caseId,
          profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
          organizationId: device.organizationId,
          deviceId: device.deviceId,
          deviceTime: DateTime.utc(2026, 9, 28, 8),
          contentVersion: 'fixture-rice@0.1.0',
          payload: const EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
          mediaPath: i < photos ? '/files/$i.jpg' : null,
        ),
    ]);
  }

  SyncNow syncNow(
    SyncGateway push,
    MediaGateway media,
    PullGateway pull, {
    int pushBatch = 200,
  }) => SyncNow(
    push: PushPendingEvents(
      outbox: store,
      gateway: push,
      device: device,
      batchSize: pushBatch,
    ),
    upload: UploadPendingMedia(queue: store, gateway: media),
    pull: ApplyPulledEvents(gateway: pull, store: store),
  );

  PullPage emptyPage() => PullPage(
    events: const [],
    nextCursor: 0,
    hasMore: false,
    serverTime: DateTime.utc(2026),
  );

  test('pushes every batch, then uploads, then pulls', () async {
    await seed(events: 3, photos: 2);
    final media = FakeMediaGateway();
    final pull = FakePullGateway([emptyPage()]);

    final report = await syncNow(
      FakeSyncGateway(acceptAll),
      media,
      pull,
      pushBatch: 2,
    )();

    expect(report.complete, isTrue);
    expect((report.pushed, report.uploaded, report.pulled), (3, 2, 0));
    expect(await store.pending(limit: 10), isEmpty);
    expect(await store.pendingMedia(limit: 10), isEmpty);
    expect(pull.cursors, [0]);
  });

  test(
    'when push is unavailable, media and pull wait for the next run',
    () async {
      await seed(events: 1, photos: 1);
      final media = FakeMediaGateway();
      final pull = FakePullGateway([emptyPage()]);

      final report = await syncNow(
        FakeSyncGateway((_) => throw const SyncFailure('offline')),
        media,
        pull,
      )();

      expect(report.unavailable, contains('offline'));
      expect(media.uploaded, isEmpty);
      expect(pull.cursors, isEmpty);
    },
  );

  test('events the server wants retried later do not loop the run', () async {
    await seed(events: 1, photos: 0);
    final push = FakeSyncGateway(
      (sent) => PushResult(
        accepted: const [],
        rejected: [
          RejectedEvent(
            eventId: sent.single.eventId,
            reason: 'invalid',
            retryable: true,
          ),
        ],
      ),
    );

    final report = await syncNow(
      push,
      FakeMediaGateway(),
      FakePullGateway([emptyPage()]),
    )();

    expect(push.calls, hasLength(1));
    expect(report.complete, isTrue);
  });

  test('when an upload fails, pull waits for the next run', () async {
    await seed(events: 2, photos: 2);
    final pull = FakePullGateway([emptyPage()]);

    final report = await syncNow(
      FakeSyncGateway(acceptAll),
      FakeMediaGateway(failAfter: 1),
      pull,
    )();

    expect((report.pushed, report.uploaded), (2, 1));
    expect(report.unavailable, contains('offline'));
    expect(pull.cursors, isEmpty);
  });
}
