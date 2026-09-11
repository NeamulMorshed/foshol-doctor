import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_port_contracts/fd_port_contracts.dart';
import 'package:test/test.dart';

const opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);

void main() {
  late FasolDatabase memoryDb;

  caseEventStoreContract('DriftCaseEventStore', () async {
    memoryDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(memoryDb);
    return (store: store, outbox: store);
  }, dispose: () => memoryDb.close());

  late FasolDatabase pulledDb;

  pulledEventStoreContract('DriftCaseEventStore', () async {
    pulledDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(pulledDb);
    return (store: store, outbox: store, pulled: store);
  }, dispose: () => pulledDb.close());

  late FasolDatabase mediaDb;

  mediaQueueContract('DriftCaseEventStore', () async {
    mediaDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(mediaDb);
    return (store: store, media: store);
  }, dispose: () => mediaDb.close());

  late FasolDatabase backlogDb;

  syncBacklogContract('DriftCaseEventStore', () async {
    backlogDb = FasolDatabase.memory();
    final store = DriftCaseEventStore(backlogDb);
    return (store: store, outbox: store, media: store, backlog: store);
  }, dispose: () => backlogDb.close());

  test('purging deletes an uploaded photo from disk', () async {
    final dir = await Directory.systemTemp.createTemp('fd_purge');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/leaf.jpg')..writeAsBytesSync([1, 2, 3]);
    final db = FasolDatabase.memory();
    addTearDown(db.close);
    final store = DriftCaseEventStore(db);
    final [event] = await store.append([
      contractDraft(contractCaseA, leaf, mediaPath: file.path),
    ]);
    await store.markUploaded(event.eventId);

    expect(await store.purgeUploadedFiles(), 1);
    expect(file.existsSync(), isFalse);
  });

  test('a failed append queues no media', () async {
    final db = FasolDatabase.memory();
    final store = DriftCaseEventStore(db);
    final duplicate = contractDraft(
      contractCaseA,
      leaf,
      mediaPath: '/files/1.jpg',
    );

    await expectLater(store.append([duplicate, duplicate]), throwsA(anything));

    expect(await store.pendingMedia(limit: 10), isEmpty);
    await db.close();
  });

  group('on a file', () {
    late Directory dir;
    late File file;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('fd_data_db');
      file = File('${dir.path}/fasol.sqlite');
    });
    tearDown(() => dir.delete(recursive: true));

    test(
      'events, device_seq and the outbox survive a close and reopen',
      () async {
        var db = FasolDatabase.file(file);
        await DriftCaseEventStore(
          db,
        ).append([contractDraft(contractCaseA, opened)]);
        await db.close();

        db = FasolDatabase.file(file);
        final store = DriftCaseEventStore(db);
        final [next] = await store.append([contractDraft(contractCaseA, leaf)]);

        expect(next.deviceSeq, 2);
        expect(await store.eventsFor(contractCaseA), hasLength(2));
        expect(await store.pending(limit: 10), hasLength(2));
        await db.close();
      },
    );

    test('runs in WAL mode with a 5 s busy timeout (plan §3.2)', () async {
      final db = FasolDatabase.file(file);

      final mode = await db.customSelect('PRAGMA journal_mode').getSingle();
      final timeout = await db.customSelect('PRAGMA busy_timeout').getSingle();

      expect(mode.data.values.single, 'wal');
      expect(timeout.data.values.single, 5000);
      await db.close();
    });
  });

  group('in memory', () {
    late FasolDatabase db;
    late DriftCaseEventStore store;

    setUp(() {
      db = FasolDatabase.memory();
      store = DriftCaseEventStore(db, now: () => DateTime.utc(2026, 9, 28, 9));
    });
    tearDown(() => db.close());

    test(
      'a failed append writes nothing and gives back its device_seq',
      () async {
        final duplicate = contractDraft(contractCaseA, opened);

        await expectLater(
          store.append([
            contractDraft(contractCaseA, leaf),
            duplicate,
            duplicate,
          ]),
          throwsA(anything),
        );

        expect(await store.eventsFor(contractCaseA), isEmpty);
        expect(await store.pending(limit: 10), isEmpty);
        final [first] = await store.append([
          contractDraft(contractCaseA, opened),
        ]);
        expect(first.deviceSeq, 1);
      },
    );

    test('accepted events record their server_seq', () async {
      final [event] = await store.append([
        contractDraft(contractCaseA, opened),
      ]);

      await store.markAccepted([
        AcceptedEvent(eventId: event.eventId, serverSeq: 41, duplicate: false),
      ]);

      final row = await db
          .customSelect('SELECT server_seq FROM case_events')
          .getSingle();
      expect(row.read<int>('server_seq'), 41);
    });

    test('dead letters keep the reason and time', () async {
      final [event] = await store.append([
        contractDraft(contractCaseA, opened),
      ]);

      await store.deadLetter([
        RejectedEvent(
          eventId: event.eventId,
          reason: 'conflict',
          retryable: false,
        ),
      ]);

      final row = await db
          .customSelect(
            'SELECT event_id, reason, recorded_at FROM dead_letters',
          )
          .getSingle();
      expect(row.read<String>('event_id'), event.eventId);
      expect(row.read<String>('reason'), 'conflict');
      expect(
        row.read<int>('recorded_at'),
        DateTime.utc(2026, 9, 28, 9).millisecondsSinceEpoch,
      );
    });
  });
}
