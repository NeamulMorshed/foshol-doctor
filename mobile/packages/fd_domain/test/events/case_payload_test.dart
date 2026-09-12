import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

CaseEvent event(CaseEventType type, Map<String, Object?> payload) =>
    CaseEvent.create(
      eventId: const EventId('01920000-0000-7000-8000-000000000009'),
      caseId: const CaseId('01920000-0000-7000-8000-0000000000c1'),
      profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
      organizationId: const OrganizationId(
        '01920000-0000-7000-8000-0000000000a1',
      ),
      deviceId: const DeviceId('01920000-0000-7000-8000-0000000000d1'),
      deviceSeq: 9,
      type: type,
      deviceTime: DateTime.utc(2026, 9, 10, 8),
      contentVersion: 'fixture-rice@0.1.0',
      payload: payload,
    );

void main() {
  const codec = EventCodec();

  test('evidence_requested decodes to its provisional typed payload', () {
    expect(
      codec.decode(
        event(CaseEventType.evidenceRequested, {
          'evidence_type': 'lesion_margin',
        }),
      ),
      const EvidenceRequested(evidenceType: EvidenceType.lesionMargin),
    );
  });

  test('an unknown evidence type in a payload is a format error', () {
    expect(
      () => codec.decode(
        event(CaseEventType.evidenceAdded, {'evidence_type': 'selfie'}),
      ),
      throwsFormatException,
    );
  });

  test('case_closed decodes to its provisional typed payload', () {
    expect(
      codec.decode(event(CaseEventType.caseClosed, {})),
      const CaseClosed(),
    );
  });

  test('every typed payload names the event type it belongs to', () {
    final payloads = <CasePayload>[
      CaseOpened(cropId: 'rice', unionId: 'u1'),
      EvidenceAdded(evidenceType: EvidenceType.leafCloseup),
      EvidenceRequested(evidenceType: EvidenceType.lesionMargin),
      CaseClosed(),
      const CaseOpened(
        cropId: 'rice',
        unionId: 'u1',
        fieldId: FieldId('01920000-0000-7000-8000-0000000000e1'),
      ),
      QualityCheckFailed(
        evidenceType: EvidenceType.leafCloseup,
        reasons: const [QualityProblem.glare, QualityProblem.tooDark],
      ),
      const DiagnosisPresented(problemId: null, band: ConfidenceBand.dontKnow),
      TreatmentIssued(
        TreatmentTemplate(
          treatmentId: 't1',
          problemId: 'p',
          steps: const [TreatmentStep(key: 'a.b', kind: StepKind.free)],
          doNotKeys: const ['c.d'],
          followUpDays: 3,
        ),
      ),
      const ActionTaken(treatmentId: 't1', stepKey: 'a.b'),
    ];
    for (final payload in payloads) {
      expect(codec.decode(event(payload.type, payload.toJson())), payload);
    }
  });

  final scores = ModelScores(
    modelVersion: 'placeholder-0.1.0',
    scores: {'bacterial_leaf_blight': 0.6, 'brown_spot': 0.4},
  );

  test(
    'evidence_added leaves out scores and a full weight, so old hashes hold',
    () {
      const plain = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);
      expect(plain.toJson(), {'evidence_type': 'leaf_closeup'});
      expect(plain.scored, isNull);

      final scored = EvidenceAdded(
        evidenceType: EvidenceType.lesionMargin,
        modelScores: scores,
        qualityWeight: 0.5,
      );
      expect(
        codec.decode(event(CaseEventType.evidenceAdded, scored.toJson())),
        scored,
      );
      expect(scored.scored!.qualityWeight, 0.5);
      expect(scored.scored!.scores, scores);
    },
  );

  test('a quality weight outside (0, 1] is a format error', () {
    expect(
      () => codec.decode(
        event(CaseEventType.evidenceAdded, {
          'evidence_type': 'leaf_closeup',
          'quality_weight': 0,
        }),
      ),
      throwsFormatException,
    );
  });

  test('each Phase 2b payload survives a round trip', () {
    final payloads = <CasePayload>[
      const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
      IncidenceRecorded(Incidence(checked: 4, affected: 3)),
      const IncidenceRecorded(Incidence.skipped()),
      const ContextAnswered.part('leaf'),
      const ContextAnswered.symptom(ContextAnswered.noSymptom),
      const ContextAnswered.question('spread_fast', answer: false),
      const DisputeRaised(problemId: 'brown_spot', band: ConfidenceBand.unsure),
      FollowUpScheduled(
        treatmentId: 'blb_standard',
        dueOn: DateTime.utc(2026, 10, 8),
      ),
      const OutcomeRecorded(
        outcome: Outcome.noChange,
        treatmentId: 'blb_standard',
      ),
      const CaseOpened(
        cropId: 'rice',
        unionId: 'u1',
        followsCaseId: CaseId('01920000-0000-7000-8000-0000000000c2'),
      ),
    ];
    for (final payload in payloads) {
      expect(
        codec.decode(event(payload.type, payload.toJson())),
        payload,
        reason: '$payload',
      );
    }
  });

  test('a malformed incidence or context answer is a format error', () {
    for (final (type, payload) in [
      (
        CaseEventType.incidenceRecorded,
        {'skipped': false, 'plants_checked': 3, 'plants_affected': 4},
      ),
      (CaseEventType.incidenceRecorded, {'skipped': 'no'}),
      (
        CaseEventType.contextAnswered,
        {'kind': 'question', 'id': 'spread_fast'},
      ),
      (
        CaseEventType.contextAnswered,
        {'kind': 'part', 'id': 'leaf', 'answer': true},
      ),
      (
        CaseEventType.outcomeRecorded,
        {'outcome': 'better', 'treatment_id': 'blb_standard'},
      ),
    ]) {
      expect(
        () => codec.decode(event(type, payload)),
        throwsFormatException,
        reason: '$payload',
      );
    }
  });

  test('a malformed inference_recorded payload is a format error', () {
    Map<String, Object?> valid() => {
      'contract_version': '1.0.0',
      'model_version': 'placeholder-0.1.0',
      'content_version': 'fixture-rice@0.1.0',
      'candidates': [
        {'problem_id': 'bacterial_leaf_blight', 'score': 0.6},
      ],
      'band': 'unsure',
      'abstain': false,
      'abstain_reason': null,
      'observed_signs': <String>[],
      'evidence_count': 1,
    };

    // A sanity check: the valid payload above decodes cleanly.
    codec.decode(event(CaseEventType.inferenceRecorded, valid()));

    for (final (reason, payload) in [
      ('missing model_version', valid()..remove('model_version')),
      ('candidates not a list', valid()..['candidates'] = 'not-a-list'),
      (
        'a candidate without problem_id',
        valid()
          ..['candidates'] = [
            {'score': 0.6},
          ],
      ),
      (
        'a candidate whose score is a string',
        valid()
          ..['candidates'] = [
            {'problem_id': 'bacterial_leaf_blight', 'score': 'high'},
          ],
      ),
      ('an unknown band', valid()..['band'] = 'kinda_sure'),
      ('missing evidence_count', valid()..remove('evidence_count')),
      ('a newer contract_version', valid()..['contract_version'] = '2.0.0'),
    ]) {
      expect(
        () => codec.decode(event(CaseEventType.inferenceRecorded, payload)),
        throwsFormatException,
        reason: reason,
      );
    }
  });
}
