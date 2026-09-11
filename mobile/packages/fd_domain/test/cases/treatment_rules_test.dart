import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const drain = 'treatment.blb.step.drain';
const copper = 'treatment.blb.step.copper';

final blb = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: drain, kind: StepKind.free),
    TreatmentStep(key: 'treatment.blb.step.remove', kind: StepKind.free),
    TreatmentStep(
      key: copper,
      kind: StepKind.purchase,
      requiresWorkerConfirmation: true,
    ),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  safetyKeys: const ['treatment.blb.safety.gloves'],
  actWithinKey: 'treatment.blb.act_within',
  followUpDays: 3,
);

final rules = CaseRules(
  modelEligible: {EvidenceType.leafCloseup},
  treatments: [blb],
);

const opened = CaseOpened(cropId: 'rice', unionId: 'fixture-union-1');
const presentedBlb = DiagnosisPresented(
  problemId: 'bacterial_leaf_blight',
  band: ConfidenceBand.fairlySure,
);

CaseDecision given(List<CasePayload> past, CaseCommand command) =>
    CaseDecider.decide(command, CaseDecider.replay(past), rules);

Matcher accepts(List<CasePayload> events) =>
    isA<CaseAccepted>().having((d) => d.events, 'events', events);

Matcher rejects(CaseRejection reason) =>
    isA<CaseRejected>().having((d) => d.reason, 'reason', reason);

void main() {
  group('CaseRules', () {
    test('finds the pack treatment for a problem', () {
      expect(rules.treatmentFor('bacterial_leaf_blight'), blb);
      expect(rules.treatmentFor('brown_spot'), isNull);
    });

    test('refuses two treatments for one problem', () {
      expect(() => CaseRules(treatments: [blb, blb]), throwsArgumentError);
    });
  });

  group('TreatmentTemplate', () {
    test('knows its steps and whether anything must be bought', () {
      expect(blb.needsPurchase, isTrue);
      expect(blb.step(copper)!.requiresWorkerConfirmation, isTrue);
      expect(blb.step('treatment.nope'), isNull);
    });

    test('round-trips through the treatment_issued payload shape', () {
      expect(TreatmentTemplate.fromJson(blb.toJson()), blb);
    });
  });

  group('presenting a diagnosis', () {
    test('issues the pinned pack treatment with it', () {
      expect(
        given(
          [opened],
          const PresentDiagnosis(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.fairlySure,
          ),
        ),
        accepts([presentedBlb, TreatmentIssued(blb)]),
      );
    });

    test('an abstained diagnosis issues no treatment', () {
      expect(
        given(
          [opened],
          const PresentDiagnosis(
            problemId: null,
            band: ConfidenceBand.dontKnow,
          ),
        ),
        accepts([
          const DiagnosisPresented(
            problemId: null,
            band: ConfidenceBand.dontKnow,
          ),
        ]),
      );
    });

    test('a problem without a pack treatment issues none', () {
      expect(
        given(
          [opened],
          const PresentDiagnosis(
            problemId: 'brown_spot',
            band: ConfidenceBand.verySure,
          ),
        ),
        accepts([
          const DiagnosisPresented(
            problemId: 'brown_spot',
            band: ConfidenceBand.verySure,
          ),
        ]),
      );
    });

    test('the same treatment is not issued twice', () {
      expect(
        given(
          [opened, presentedBlb, TreatmentIssued(blb)],
          const PresentDiagnosis(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.verySure,
          ),
        ),
        accepts([
          const DiagnosisPresented(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.verySure,
          ),
        ]),
      );
    });

    test('needs an open case', () {
      expect(
        given(
          const [],
          const PresentDiagnosis(
            problemId: null,
            band: ConfidenceBand.dontKnow,
          ),
        ),
        rejects(CaseRejection.notOpen),
      );
    });
  });

  group('marking a step done', () {
    final issued = <CasePayload>[opened, presentedBlb, TreatmentIssued(blb)];

    test('records a free step', () {
      expect(
        given(issued, const TakeAction(stepKey: drain)),
        accepts([
          const ActionTaken(treatmentId: 'blb_standard', stepKey: drain),
        ]),
      );
    });

    test('a step is done once', () {
      expect(
        given([
          ...issued,
          const ActionTaken(treatmentId: 'blb_standard', stepKey: drain),
        ], const TakeAction(stepKey: drain)),
        rejects(CaseRejection.stepAlreadyDone),
      );
    });

    test('a gated purchase step waits for the field worker (Phase 2)', () {
      expect(
        given(issued, const TakeAction(stepKey: copper)),
        rejects(CaseRejection.needsWorkerConfirmation),
      );
    });

    test('a step outside the issued treatment is rejected', () {
      expect(
        given(issued, const TakeAction(stepKey: 'treatment.nope')),
        rejects(CaseRejection.unknownStep),
      );
    });

    test('nothing to mark before a treatment is issued', () {
      expect(
        given([opened], const TakeAction(stepKey: drain)),
        rejects(CaseRejection.noTreatment),
      );
    });
  });

  group('quality failures', () {
    test('record their reasons', () {
      expect(
        given(
          [opened],
          const RecordQualityFailure(
            evidenceType: EvidenceType.leafCloseup,
            reasons: [QualityProblem.blurry],
          ),
        ),
        accepts([
          QualityCheckFailed(
            evidenceType: EvidenceType.leafCloseup,
            reasons: const [QualityProblem.blurry],
          ),
        ]),
      );
    });

    test('need at least one reason', () {
      expect(
        () => QualityCheckFailed(
          evidenceType: EvidenceType.leafCloseup,
          reasons: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  test('a case can open on a field', () {
    const field = FieldId('01920000-0000-7000-8000-0000000000e1');
    expect(
      given(
        const [],
        const OpenCase(
          cropId: 'rice',
          unionId: 'fixture-union-1',
          fieldId: field,
        ),
      ),
      accepts([
        const CaseOpened(
          cropId: 'rice',
          unionId: 'fixture-union-1',
          fieldId: field,
        ),
      ]),
    );
  });
}
