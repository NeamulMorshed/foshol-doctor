import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

import '../support/fakes.dart';

const pack = 'fixture-rice@0.1.0';
const device = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);
const farmer = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);

void main() {
  late InMemoryCaseEventStore store;
  late InMemoryProfileStore profiles;
  late DiagnosePhoto diagnosePhoto;

  setUp(() async {
    store = InMemoryCaseEventStore();
    profiles = InMemoryProfileStore();
    await profiles.saveActive(farmer);
    final ids = SequentialIds();
    final clock = FixedClock(DateTime.utc(2026, 9, 28, 8));
    final rules = FakeAgronomyRules(
      activeVersion: pack,
      packs: {
        pack: CaseRules(modelEligible: {EvidenceType.leafCloseup}),
      },
    );
    final models = InMemoryModelRegistry(
      activeVersion: 'placeholder-0.1.0',
      installed: {
        'placeholder-0.1.0': InstalledModel(
          model: ScriptedModel('placeholder-0.1.0', {
            'bacterial_leaf_blight': 0.9,
            'brown_spot': 0.1,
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
    diagnosePhoto = DiagnosePhoto(
      profiles: profiles,
      ids: ids,
      cases: HandleCaseCommand(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      ),
      diagnose: DiagnoseEvidence(
        store: store,
        rules: rules,
        models: models,
        clock: clock,
        ids: ids,
        device: device,
      ),
    );
  });

  test(
    'the first photo opens a case on a silent new field and answers',
    () async {
      final outcome = await diagnosePhoto(imagePath: '/files/evidence/1.jpg');

      final diagnosed = outcome as PhotoDiagnosed;
      expect(diagnosed.result.top.problemId, 'bacterial_leaf_blight');
      expect(diagnosed.lessCertain, isFalse);
      final field = (await profiles.firstField(farmer.id))!;
      final events = await store.eventsFor(diagnosed.caseId);
      expect(
        [for (final e in events) e.type],
        [
          CaseEventType.caseOpened,
          CaseEventType.evidenceAdded,
          CaseEventType.inferenceRecorded,
        ],
      );
      expect(
        const EventCodec().decode(events.first),
        CaseOpened(
          cropId: 'rice',
          unionId: 'fixture-union-1',
          fieldId: field.id,
        ),
      );
      expect(await store.pendingMedia(limit: 5), hasLength(1));
    },
  );

  test('a second case reuses the same field', () async {
    await diagnosePhoto(imagePath: '/files/evidence/1.jpg');
    final field = (await profiles.firstField(farmer.id))!;

    final second =
        await diagnosePhoto(imagePath: '/files/evidence/2.jpg')
            as PhotoDiagnosed;

    final opened =
        const EventCodec().decode((await store.eventsFor(second.caseId)).first)
            as CaseOpened;
    expect(opened.fieldId, field.id);
  });

  test(
    'a photo kept after a failed check is recorded and less certain',
    () async {
      final outcome =
          await diagnosePhoto(
                imagePath: '/files/evidence/1.jpg',
                qualityProblems: const [QualityProblem.blurry],
              )
              as PhotoDiagnosed;

      expect(outcome.lessCertain, isTrue);
      expect(
        [for (final e in await store.eventsFor(outcome.caseId)) e.type],
        [
          CaseEventType.caseOpened,
          CaseEventType.qualityCheckFailed,
          CaseEventType.evidenceAdded,
          CaseEventType.inferenceRecorded,
        ],
      );
    },
  );

  test('another photo in the same case does not open it again', () async {
    final first =
        await diagnosePhoto(imagePath: '/files/evidence/1.jpg')
            as PhotoDiagnosed;

    await diagnosePhoto(
      imagePath: '/files/evidence/2.jpg',
      caseId: first.caseId,
    );

    expect(
      [
        for (final e in await store.eventsFor(first.caseId)) e.type,
      ].where((t) => t == CaseEventType.caseOpened),
      hasLength(1),
    );
  });

  test('no active profile, no diagnosis', () async {
    final empty = InMemoryProfileStore();
    final outcome = await DiagnosePhoto(
      profiles: empty,
      ids: SequentialIds(),
      cases: diagnosePhoto.cases,
      diagnose: diagnosePhoto.diagnose,
    )(imagePath: '/files/evidence/1.jpg');

    expect(
      outcome,
      isA<PhotoFailed>().having(
        (f) => f.reason,
        'reason',
        PhotoFailure.noProfile,
      ),
    );
  });

  test('a photo check after "no change" names the earlier case', () async {
    const earlier = CaseId('01920000-0000-7000-8000-0000000000c2');

    final outcome =
        await diagnosePhoto(
              imagePath: '/files/evidence/1.jpg',
              followsCaseId: earlier,
            )
            as PhotoDiagnosed;

    final opened =
        const EventCodec().decode((await store.eventsFor(outcome.caseId)).first)
            as CaseOpened;
    expect(opened.followsCaseId, earlier);
  });
}
