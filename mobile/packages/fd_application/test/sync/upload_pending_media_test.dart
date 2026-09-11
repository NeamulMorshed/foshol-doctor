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
const model = 'placeholder-0.1.0';

void main() {
  late InMemoryCaseEventStore store;
  late SequentialIds ids;

  setUp(() {
    store = InMemoryCaseEventStore();
    ids = SequentialIds();
  });

  Future<EventId> photo(String path) async {
    final [event] = await store.append([
      EventDraft(
        eventId: ids.newEventId(),
        caseId: caseId,
        profileId: profileId,
        organizationId: device.organizationId,
        deviceId: device.deviceId,
        deviceTime: DateTime.utc(2026, 9, 28, 8),
        contentVersion: pack,
        payload: const EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
        mediaPath: path,
      ),
    ]);
    return event.eventId;
  }

  test(
    'diagnosing a photo queues it under its evidence_added event id',
    () async {
      final rules = FakeAgronomyRules(
        activeVersion: pack,
        packs: {
          pack: CaseRules(modelEligible: {EvidenceType.leafCloseup}),
        },
      );
      final models = InMemoryModelRegistry(
        activeVersion: model,
        installed: {
          model: InstalledModel(
            model: ScriptedModel(model, {
              'bacterial_leaf_blight': 0.9,
              'healthy': 0.1,
            }),
            calibration: const Calibration(
              temperature: 1,
              defaultFloor: 0.5,
              verySureAt: 0.85,
              fairlySureAt: 0.65,
            ),
          ),
        },
      );
      final clock = FixedClock(DateTime.utc(2026, 9, 28, 8));
      await HandleCaseCommand(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      )(
        caseId: caseId,
        profileId: profileId,
        command: const OpenCase(cropId: 'rice', unionId: 'u1'),
      );

      final outcome =
          await DiagnoseEvidence(
            store: store,
            rules: rules,
            models: models,
            clock: clock,
            ids: ids,
            device: device,
          )(
            caseId: caseId,
            profileId: profileId,
            imagePath: '/files/leaf-1.jpg',
            evidenceType: EvidenceType.leafCloseup,
          );

      final evidence = (outcome as Diagnosed).events.firstWhere(
        (e) => e.type == CaseEventType.evidenceAdded,
      );
      final [queued] = await store.pendingMedia(limit: 10);
      expect(
        (queued.evidenceId, queued.path),
        (evidence.eventId, '/files/leaf-1.jpg'),
      );
    },
  );

  test('with nothing queued there is nothing to upload', () async {
    final outcome = await UploadPendingMedia(
      queue: store,
      gateway: FakeMediaGateway(),
    )();
    expect(outcome, isA<NothingToUpload>());
  });

  test('uploads oldest first and each one leaves the queue', () async {
    final first = await photo('/files/1.jpg');
    final second = await photo('/files/2.jpg');
    final gateway = FakeMediaGateway();

    final outcome = await UploadPendingMedia(queue: store, gateway: gateway)();

    expect(outcome, isA<Uploaded>().having((o) => o.uploaded, 'uploaded', 2));
    expect(gateway.uploaded, [first, second]);
    expect(await store.pendingMedia(limit: 10), isEmpty);
  });

  test(
    'a failure stops the run and the created upload URL is kept for resuming',
    () async {
      await photo('/files/1.jpg');
      final second = await photo('/files/2.jpg');

      final outcome = await UploadPendingMedia(
        queue: store,
        gateway: FakeMediaGateway(failAfter: 1),
      )();

      expect(
        outcome,
        isA<UploadUnavailable>().having((o) => o.uploaded, 'uploaded', 1),
      );
      final [pending] = await store.pendingMedia(limit: 10);
      expect(pending.evidenceId, second);
      expect(pending.uploadUrl, Uri.parse('http://tus.test/v1/media/$second'));
    },
  );

  test('a missing file leaves the queue and the rest still upload', () async {
    final gone = await photo('/files/gone.jpg');
    final kept = await photo('/files/kept.jpg');
    final gateway = FakeMediaGateway(missing: {gone});

    final outcome = await UploadPendingMedia(queue: store, gateway: gateway)();

    expect(
      outcome,
      isA<Uploaded>()
          .having((o) => o.uploaded, 'uploaded', 1)
          .having((o) => o.missing, 'missing', 1),
    );
    expect(gateway.uploaded, [kept]);
    expect(await store.pendingMedia(limit: 10), isEmpty);
  });
}
