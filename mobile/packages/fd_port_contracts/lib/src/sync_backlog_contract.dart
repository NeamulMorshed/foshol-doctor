import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import 'case_event_store_contract.dart';

typedef BacklogUnderTest = ({
  CaseEventStore store,
  EventOutbox outbox,
  MediaQueue media,
  SyncBacklog backlog,
});

const _opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const _leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);

void syncBacklogContract(
  String name,
  Future<BacklogUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the SyncBacklog contract', () {
    late BacklogUnderTest s;

    setUp(() async => s = await create());
    if (dispose != null) tearDown(dispose);

    test(
      'counts events and photos waiting; accepted and uploaded ones leave',
      () async {
        final [opened, leaf] = await s.store.append([
          contractDraft(contractCaseA, _opened),
          contractDraft(contractCaseA, _leaf, mediaPath: '/files/1.jpg'),
        ]);
        expect(await s.backlog.waiting(), 3);

        await s.outbox.markAccepted([
          AcceptedEvent(
            eventId: opened.eventId,
            serverSeq: 1,
            duplicate: false,
          ),
          AcceptedEvent(eventId: leaf.eventId, serverSeq: 2, duplicate: false),
        ]);
        expect(await s.backlog.waiting(), 1);

        await s.media.markUploaded(leaf.eventId);
        expect(await s.backlog.waiting(), 0);
      },
    );

    test('a dead-lettered event is not waiting', () async {
      final [opened] = await s.store.append([
        contractDraft(contractCaseA, _opened),
      ]);

      await s.outbox.deadLetter([
        RejectedEvent(
          eventId: opened.eventId,
          reason: 'forbidden',
          retryable: false,
        ),
      ]);

      expect(await s.backlog.waiting(), 0);
    });

    // Deferred (profile_claimed) is still unsent: the badge must not say "all sent".
    test('a deferred event is still waiting', () async {
      final [opened] = await s.store.append([
        contractDraft(contractCaseA, _opened),
      ]);

      await s.outbox.defer([
        RejectedEvent(
          eventId: opened.eventId,
          reason: 'profile_claimed',
          retryable: true,
        ),
      ], const Duration(hours: 6));

      expect(await s.backlog.waiting(), 1);
    });
  });
}
