import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import 'case_event_store_contract.dart';

typedef MediaUnderTest = ({CaseEventStore store, MediaQueue media});

const _leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);
const _opened = CaseOpened(cropId: 'rice', unionId: 'u1');

void mediaQueueContract(
  String name,
  Future<MediaUnderTest> Function() create, {
  Future<void> Function()? dispose,
}) {
  group('$name meets the MediaQueue contract', () {
    late MediaUnderTest s;

    setUp(() async => s = await create());
    if (dispose != null) tearDown(dispose);

    Future<EventId> photo(String path) async {
      final [event] = await s.store.append([
        contractDraft(contractCaseA, _leaf, mediaPath: path),
      ]);
      return event.eventId;
    }

    test(
      'an event with a media path queues its file under the event id',
      () async {
        await s.store.append([contractDraft(contractCaseA, _opened)]);
        final evidence = await photo('/files/leaf-1.jpg');

        final [pending] = await s.media.pendingMedia(limit: 10);

        expect(
          (pending.evidenceId, pending.path, pending.uploadUrl),
          (evidence, '/files/leaf-1.jpg', null),
        );
      },
    );

    test('pending media come oldest first, up to the limit', () async {
      final first = await photo('/files/1.jpg');
      final second = await photo('/files/2.jpg');
      await photo('/files/3.jpg');

      final pending = await s.media.pendingMedia(limit: 2);

      expect([for (final m in pending) m.evidenceId], [first, second]);
    });

    test('a remembered upload URL comes back with the pending item', () async {
      final evidence = await photo('/files/1.jpg');
      final url = Uri.parse('http://tus.test/v1/media/$evidence+abc');

      await s.media.rememberUploadUrl(evidence, url);

      expect((await s.media.pendingMedia(limit: 10)).single.uploadUrl, url);
    });

    test('uploaded and missing files leave the queue', () async {
      final uploaded = await photo('/files/1.jpg');
      final missing = await photo('/files/2.jpg');
      final waiting = await photo('/files/3.jpg');

      await s.media.markUploaded(uploaded);
      await s.media.markMissing(missing);

      expect(
        [for (final m in await s.media.pendingMedia(limit: 10)) m.evidenceId],
        [waiting],
      );
    });

    test('uploaded files are purged once; waiting ones stay queued', () async {
      final uploaded = await photo('/files/1.jpg');
      final waiting = await photo('/files/2.jpg');
      await s.media.markUploaded(uploaded);

      expect(await s.media.purgeUploadedFiles(), 1);
      expect(await s.media.purgeUploadedFiles(), 0);
      expect(
        [for (final m in await s.media.pendingMedia(limit: 10)) m.evidenceId],
        [waiting],
      );
    });

    test(
      'a file already missing on disk is purged anyway, alongside the rest',
      () async {
        final missing = await photo('/files/already-gone.jpg');
        final present = await photo('/files/2.jpg');
        await s.media.markUploaded(missing);
        await s.media.markUploaded(present);

        expect(await s.media.purgeUploadedFiles(), 2);
        expect(await s.media.pendingMedia(limit: 10), isEmpty);
      },
    );
  });
}
