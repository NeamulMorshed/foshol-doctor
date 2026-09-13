import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

final blbTreatment = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free),
    TreatmentStep(key: 'treatment.blb.step.remove', kind: StepKind.free),
    TreatmentStep(
      key: 'treatment.blb.step.copper',
      kind: StepKind.purchase,
      requiresWorkerConfirmation: true,
    ),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  safetyKeys: const ['treatment.blb.safety.gloves'],
  actWithinKey: 'treatment.blb.act_within',
  followUpDays: 3,
);

CaseEvent fixtureEvent(String name) => CaseEvent.fromJson(
  jsonDecode(
        File(
          '../../../contracts/fixtures/v1/events/valid/$name',
        ).readAsStringSync(),
      )
      as Map<String, Object?>,
);

CaseEvent withPayload(
  CaseEventType type,
  Map<String, Object?> payload, {
  int schemaVersion = 1,
}) {
  final base = fixtureEvent('case_opened.json');
  return CaseEvent(
    eventId: base.eventId,
    caseId: base.caseId,
    profileId: base.profileId,
    organizationId: base.organizationId,
    deviceId: base.deviceId,
    deviceSeq: base.deviceSeq,
    type: type,
    schemaVersion: schemaVersion,
    deviceTime: base.deviceTime,
    contentVersion: base.contentVersion,
    payload: payload,
    payloadSha256: canonicalSha256(payload),
  );
}

void main() {
  const codec = EventCodec();

  test('case_opened decodes to its typed payload', () {
    expect(
      codec.decode(fixtureEvent('case_opened.json')),
      const CaseOpened(cropId: 'rice', unionId: 'fixture-union'),
    );
  });

  test('evidence_added decodes to its typed payload', () {
    expect(
      codec.decode(fixtureEvent('evidence_added.json')),
      const EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
    );
  });

  test('typed payloads serialise back to the contract payload and hash', () {
    for (final name in ['case_opened.json', 'evidence_added.json']) {
      final event = fixtureEvent(name);
      expect(
        canonicalSha256(codec.decode(event).toJson()),
        event.payloadSha256,
      );
    }
  });

  test('a type without a frozen payload schema decodes untyped', () {
    final payload = codec.decode(
      withPayload(CaseEventType.escalationRaised, {'step': 1}),
    );
    expect(
      payload,
      isA<UntypedPayload>()
          .having((p) => p.type, 'type', CaseEventType.escalationRaised)
          .having((p) => p.fields, 'fields', {'step': 1}),
    );
  });

  test('a typed payload with a missing field is a format error', () {
    expect(
      () => codec.decode(
        withPayload(CaseEventType.caseOpened, {'crop_id': 'rice'}),
      ),
      throwsFormatException,
    );
  });

  test('an older schema version is upcast before decoding', () {
    final codecV2 = EventCodec(
      currentSchemaVersion: 2,
      upcasters: {
        (CaseEventType.caseOpened, 1): (p) => {
          'crop_id': p['crop_id'],
          'union_id': p['union'],
        },
      },
    );
    expect(
      codecV2.decode(
        withPayload(CaseEventType.caseOpened, {
          'crop_id': 'rice',
          'union': 'u1',
        }),
      ),
      const CaseOpened(cropId: 'rice', unionId: 'u1'),
    );
  });

  test('upcasting never changes the stored envelope payload', () {
    final codecV2 = EventCodec(
      currentSchemaVersion: 2,
      upcasters: {
        (CaseEventType.caseOpened, 1): (p) =>
            p..['union_id'] = p.remove('union'),
      },
    );
    final event = withPayload(CaseEventType.caseOpened, {
      'crop_id': 'rice',
      'union': 'u1',
    });

    codecV2.decode(event);

    expect(event.payload, {'crop_id': 'rice', 'union': 'u1'});
    expect(canonicalSha256(event.payload), event.payloadSha256);
  });

  test('a missing upcaster is a programming error', () {
    const codecV2 = EventCodec(currentSchemaVersion: 2);
    expect(
      () => codecV2.decode(fixtureEvent('case_opened.json')),
      throwsStateError,
    );
  });

  test('a schema version newer than this app is a format error', () {
    final newer = withPayload(CaseEventType.caseOpened, {
      'crop_id': 'rice',
      'union_id': 'u1',
    }, schemaVersion: 2);
    expect(() => codec.decode(newer), throwsFormatException);
  });

  test('consent fixtures decode to typed payloads', () {
    CaseEvent fixture(String name) => CaseEvent.fromJson(
      jsonDecode(
            File(
              '../../../contracts/fixtures/v1/events/valid/$name.json',
            ).readAsStringSync(),
          )
          as Map<String, Object?>,
    );

    expect(
      const EventCodec().decode(fixture('consent_granted')),
      const ConsentGranted(consentTextVersion: 'bn-2026-09-v1'),
    );
    expect(
      const EventCodec().decode(fixture('consent_withdrawn')),
      const ConsentWithdrawn(),
    );
  });

  test('Phase 1b fixtures decode to typed payloads and keep their hashes', () {
    final expected = <String, CasePayload>{
      'case_opened_with_field.json': const CaseOpened(
        cropId: 'rice',
        unionId: 'fixture-union-1',
        fieldId: FieldId('01920000-0000-7000-8000-0000000000e1'),
      ),
      'quality_check_failed.json': QualityCheckFailed(
        evidenceType: EvidenceType.leafCloseup,
        reasons: const [QualityProblem.blurry],
      ),
      'diagnosis_presented.json': const DiagnosisPresented(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.fairlySure,
      ),
      'diagnosis_presented_abstain.json': const DiagnosisPresented(
        problemId: null,
        band: ConfidenceBand.dontKnow,
      ),
      'treatment_issued.json': TreatmentIssued(blbTreatment),
      'action_taken.json': const ActionTaken(
        treatmentId: 'blb_standard',
        stepKey: 'treatment.blb.step.drain',
      ),
    };
    for (final MapEntry(key: name, value: payload) in expected.entries) {
      final event = fixtureEvent(name);
      final decoded = codec.decode(event);
      expect(decoded, payload, reason: name);
      expect(
        canonicalSha256(decoded.toJson()),
        event.payloadSha256,
        reason: name,
      );
    }
  });

  test('Phase 2b fixtures decode to typed payloads and keep their hashes', () {
    const scores = {
      'bacterial_leaf_blight': 0.6,
      'brown_spot': 0.3,
      'tungro': 0.05,
      'healthy': 0.03,
      'not_rice_leaf': 0.02,
    };
    final expected = <String, CasePayload>{
      'evidence_added.json': const EvidenceAdded(
        evidenceType: EvidenceType.leafCloseup,
      ),
      'evidence_added_scored.json': EvidenceAdded(
        evidenceType: EvidenceType.lesionMargin,
        modelScores: ModelScores(
          modelVersion: 'placeholder-0.1.0',
          scores: scores,
        ),
        qualityWeight: 0.5,
      ),
      'inference_recorded.json': InferenceRecorded(
        InferenceResult(
          modelVersion: 'placeholder-0.1.0',
          contentVersion: 'fixture-rice@0.1.0',
          candidates: [
            for (final e in scores.entries) Candidate(e.key, e.value),
          ],
          band: ConfidenceBand.unsure,
          abstainReason: null,
          observedSigns: const [],
          evidenceCount: 1,
        ),
      ),
      'evidence_requested.json': const EvidenceRequested(
        evidenceType: EvidenceType.lesionMargin,
      ),
      'evidence_skipped.json': const EvidenceSkipped(
        evidenceType: EvidenceType.lesionMargin,
      ),
      'incidence_recorded.json': IncidenceRecorded(
        Incidence(checked: 4, affected: 3),
      ),
      'incidence_recorded_skipped.json': const IncidenceRecorded(
        Incidence.skipped(),
      ),
      'context_answered.json': const ContextAnswered.symptom(
        'leaf_margin_streaks',
      ),
      'context_answered_question.json': const ContextAnswered.question(
        'spread_fast',
        answer: true,
      ),
      'dispute_raised.json': const DisputeRaised(
        problemId: 'bacterial_leaf_blight',
        band: ConfidenceBand.fairlySure,
      ),
      'follow_up_scheduled.json': FollowUpScheduled(
        treatmentId: 'blb_standard',
        dueOn: DateTime.utc(2026, 10, 8),
      ),
      'outcome_recorded.json': const OutcomeRecorded(
        outcome: Outcome.worse,
        treatmentId: 'blb_standard',
      ),
      'case_closed.json': const CaseClosed(),
      'case_opened_follow_up.json': const CaseOpened(
        cropId: 'rice',
        unionId: 'fixture-union-1',
        fieldId: FieldId('01920000-0000-7000-8000-0000000000e1'),
        followsCaseId: CaseId('01920000-0000-7000-8000-0000000000c2'),
      ),
    };
    for (final MapEntry(key: name, value: payload) in expected.entries) {
      final event = fixtureEvent(name);
      final decoded = codec.decode(event);
      expect(decoded, payload, reason: name);
      expect(
        canonicalSha256(decoded.toJson()),
        event.payloadSha256,
        reason: name,
      );
    }
  });
}
