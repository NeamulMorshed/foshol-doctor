import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const pack = 'fixture-rice@0.1.0';
const caseId = CaseId('01920000-0000-7000-8000-0000000000c1');
const profileId = ProfileId('01920000-0000-7000-8000-0000000000f1');
const drain = 'treatment.blb.step.drain';

final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [TreatmentStep(key: drain, kind: StepKind.free)],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  followUpDays: 3,
);

InferenceResult answer(
  String top,
  ConfidenceBand band, {
  AbstainReason? abstain,
}) => InferenceResult(
  modelVersion: 'placeholder-0.1.0',
  contentVersion: pack,
  candidates: [Candidate(top, 0.9)],
  band: band,
  abstainReason: abstain,
  observedSigns: const [],
  evidenceCount: 1,
);

void main() {
  late InMemoryCaseEventStore store;
  late HandleCaseCommand cases;
  late PresentResult present;

  setUp(() async {
    store = InMemoryCaseEventStore();
    cases = HandleCaseCommand(
      store: store,
      rules: FakeAgronomyRules(
        activeVersion: pack,
        packs: {
          pack: CaseRules(treatments: [blb]),
        },
      ),
      models: InMemoryModelRegistry(
        activeVersion: 'placeholder-0.1.0',
        installed: const {},
      ),
      clock: FixedClock(DateTime.utc(2026, 9, 28, 8)),
      ids: SequentialIds(),
      device: const DeviceContext(
        organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
        deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
      ),
    );
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
    );
    present = PresentResult(cases: cases, store: store);
  });

  test('records the answer and hands back the issued treatment', () async {
    final shown = await present(
      caseId: caseId,
      profileId: profileId,
      result: answer('bacterial_leaf_blight', ConfidenceBand.fairlySure),
    );

    expect(shown.treatment, blb);
    expect(shown.doneSteps, isEmpty);
    expect(
      [for (final e in await store.eventsFor(caseId)) e.type],
      [
        CaseEventType.caseOpened,
        CaseEventType.diagnosisPresented,
        CaseEventType.treatmentIssued,
        CaseEventType.followUpScheduled,
      ],
    );
  });

  test(
    'an abstained answer is recorded without a problem, and no treatment',
    () async {
      final shown = await present(
        caseId: caseId,
        profileId: profileId,
        result: answer(
          'bacterial_leaf_blight',
          ConfidenceBand.dontKnow,
          abstain: AbstainReason.belowClassFloor,
        ),
      );

      expect(shown.treatment, isNull);
      final last = const EventCodec().decode(
        (await store.eventsFor(caseId)).last,
      );
      expect(
        last,
        const DiagnosisPresented(
          problemId: null,
          band: ConfidenceBand.dontKnow,
        ),
      );
    },
  );

  test('steps marked done come back when the result is shown again', () async {
    final confident = answer('bacterial_leaf_blight', ConfidenceBand.verySure);
    await present(caseId: caseId, profileId: profileId, result: confident);
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: const TakeAction(stepKey: drain),
    );

    final again = await present(
      caseId: caseId,
      profileId: profileId,
      result: confident,
    );

    expect(again.doneSteps, {drain});
    expect(again.treatment, blb);
  });

  test(
    'a treatment\'s first presentation schedules its follow-up, once',
    () async {
      final confident = answer(
        'bacterial_leaf_blight',
        ConfidenceBand.verySure,
      );

      final first = await present(
        caseId: caseId,
        profileId: profileId,
        result: confident,
      );
      final again = await present(
        caseId: caseId,
        profileId: profileId,
        result: confident,
      );

      // 08:00 UTC on 28 September is the 28th in Dhaka; the treatment waits 3 days.
      expect(first.newFollowUp?.dueOn, DateTime.utc(2026, 10, 1));
      expect(again.newFollowUp, isNull);
    },
  );

  test(
    'a loop stopped below "very sure" is provisional; incidence comes back',
    () async {
      await cases(
        caseId: caseId,
        profileId: profileId,
        command: const RequestEvidence(evidenceType: EvidenceType.lesionMargin),
      );
      await cases(
        caseId: caseId,
        profileId: profileId,
        command: const SkipEvidence(),
      );
      await cases(
        caseId: caseId,
        profileId: profileId,
        command: RecordIncidence(Incidence(checked: 4, affected: 1)),
      );

      final shown = await present(
        caseId: caseId,
        profileId: profileId,
        result: answer('bacterial_leaf_blight', ConfidenceBand.fairlySure),
      );

      expect(shown.provisional, isTrue);
      expect(shown.incidence, Incidence(checked: 4, affected: 1));
      expect(shown.disputed, isFalse);
    },
  );

  test('a "very sure" answer is never provisional', () async {
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: const RequestEvidence(evidenceType: EvidenceType.lesionMargin),
    );
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: const SkipEvidence(),
    );

    final shown = await present(
      caseId: caseId,
      profileId: profileId,
      result: answer('bacterial_leaf_blight', ConfidenceBand.verySure),
    );

    expect(shown.provisional, isFalse);
  });
}
