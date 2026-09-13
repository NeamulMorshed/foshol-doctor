import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

var _seq = 0;

CaseEvent event(
  String caseSuffix,
  CasePayload payload, {
  DateTime? deviceTime,
}) => CaseEvent.create(
  eventId: EventId(
    '01920000-0000-7000-8000-${(++_seq).toString().padLeft(12, '0')}',
  ),
  caseId: CaseId('01920000-0000-7000-8000-0000000000$caseSuffix'),
  profileId: const ProfileId('01920000-0000-7000-8000-0000000000f1'),
  organizationId: const OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: const DeviceId('01920000-0000-7000-8000-0000000000d1'),
  deviceSeq: _seq,
  type: payload.type,
  deviceTime: deviceTime ?? DateTime.utc(2026, 10, 5, 8),
  contentVersion: 'fixture-rice@0.1.0',
  payload: payload.toJson(),
);

void main() {
  test(
    'two cases opened on different days, each with one diagnosis: newest first',
    () {
      final day1 = DateTime.utc(2026, 10, 5, 8);
      final day2 = DateTime.utc(2026, 10, 7, 8);
      final cases = CaseHistory.fromEvents([
        event(
          'c1',
          const CaseOpened(cropId: 'rice', unionId: 'u1'),
          deviceTime: day1,
        ),
        event(
          'c1',
          const DiagnosisPresented(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.verySure,
          ),
          deviceTime: day1,
        ),
        event(
          'c2',
          const CaseOpened(cropId: 'rice', unionId: 'u1'),
          deviceTime: day2,
        ),
        event(
          'c2',
          const DiagnosisPresented(
            problemId: 'blast',
            band: ConfidenceBand.fairlySure,
          ),
          deviceTime: day2,
        ),
      ]);

      expect(cases, hasLength(2));
      expect(
        cases[0].caseId,
        const CaseId('01920000-0000-7000-8000-0000000000c2'),
      );
      expect(cases[0].problemId, 'blast');
      expect(cases[0].band, ConfidenceBand.fairlySure);
      expect(cases[0].openedAt, day2);
      expect(cases[0].closed, isFalse);
      expect(cases[0].outOfScope, isFalse);
      expect(
        cases[1].caseId,
        const CaseId('01920000-0000-7000-8000-0000000000c1'),
      );
      expect(cases[1].problemId, 'bacterial_leaf_blight');
      expect(cases[1].band, ConfidenceBand.verySure);
      expect(cases[1].openedAt, day1);
      expect(cases[1].closed, isFalse);
      expect(cases[1].outOfScope, isFalse);
    },
  );

  test('a case with two diagnosis_presented events: the last one wins', () {
    final cases = CaseHistory.fromEvents([
      event('c1', const CaseOpened(cropId: 'rice', unionId: 'u1')),
      event(
        'c1',
        const DiagnosisPresented(
          problemId: 'bacterial_leaf_blight',
          band: ConfidenceBand.unsure,
        ),
      ),
      event(
        'c1',
        const DiagnosisPresented(
          problemId: 'blast',
          band: ConfidenceBand.verySure,
        ),
      ),
    ]);

    expect(cases, hasLength(1));
    expect(cases.single.problemId, 'blast');
    expect(cases.single.band, ConfidenceBand.verySure);
    expect(cases.single.outOfScope, isFalse);
  });

  test('a case with case_closed: closed is true', () {
    final cases = CaseHistory.fromEvents([
      event('c1', const CaseOpened(cropId: 'rice', unionId: 'u1')),
      event(
        'c1',
        const DiagnosisPresented(
          problemId: 'bacterial_leaf_blight',
          band: ConfidenceBand.verySure,
        ),
      ),
      event('c1', const CaseClosed()),
    ]);

    expect(cases.single.closed, isTrue);
    expect(cases.single.outOfScope, isFalse);
  });

  test('a case with case_opened only (no diagnosis) is not listed', () {
    final cases = CaseHistory.fromEvents([
      event('c1', const CaseOpened(cropId: 'rice', unionId: 'u1')),
    ]);

    expect(cases, isEmpty);
  });

  test('an abstained diagnosis is listed with a null problemId', () {
    final cases = CaseHistory.fromEvents([
      event('c1', const CaseOpened(cropId: 'rice', unionId: 'u1')),
      event(
        'c1',
        const DiagnosisPresented(
          problemId: null,
          band: ConfidenceBand.dontKnow,
        ),
      ),
    ]);

    expect(cases.single.problemId, isNull);
    expect(cases.single.band, ConfidenceBand.dontKnow);
    expect(cases.single.outOfScope, isFalse);
  });

  test('followsCaseId is carried from CaseOpened', () {
    final cases = CaseHistory.fromEvents([
      event(
        'c2',
        const CaseOpened(
          cropId: 'rice',
          unionId: 'u1',
          followsCaseId: CaseId('01920000-0000-7000-8000-0000000000c1'),
        ),
      ),
      event(
        'c2',
        const DiagnosisPresented(
          problemId: 'bacterial_leaf_blight',
          band: ConfidenceBand.verySure,
        ),
      ),
    ]);

    expect(
      cases.single.followsCaseId,
      const CaseId('01920000-0000-7000-8000-0000000000c1'),
    );
    expect(cases.single.outOfScope, isFalse);
  });

  test('two cases opened at the same instant: the higher deviceSeq first', () {
    final sameInstant = DateTime.utc(2026, 10, 5, 8);
    final cases = CaseHistory.fromEvents([
      event(
        'c1',
        const CaseOpened(cropId: 'rice', unionId: 'u1'),
        deviceTime: sameInstant,
      ),
      event(
        'c1',
        const DiagnosisPresented(
          problemId: 'bacterial_leaf_blight',
          band: ConfidenceBand.verySure,
        ),
        deviceTime: sameInstant,
      ),
      event(
        'c2',
        const CaseOpened(cropId: 'rice', unionId: 'u1'),
        deviceTime: sameInstant,
      ),
      event(
        'c2',
        const DiagnosisPresented(
          problemId: 'blast',
          band: ConfidenceBand.fairlySure,
        ),
        deviceTime: sameInstant,
      ),
    ]);

    expect(
      [for (final c in cases) c.caseId],
      [
        const CaseId('01920000-0000-7000-8000-0000000000c2'),
        const CaseId('01920000-0000-7000-8000-0000000000c1'),
      ],
    );
    expect(cases.every((c) => !c.outOfScope), isTrue);
  });

  test('events of other types mixed in are ignored, not thrown on', () {
    final cases = CaseHistory.fromEvents([
      event('c1', const CaseOpened(cropId: 'rice', unionId: 'u1')),
      event('c1', const EvidenceAdded(evidenceType: EvidenceType.leafCloseup)),
      event(
        'c1',
        const DiagnosisPresented(
          problemId: 'bacterial_leaf_blight',
          band: ConfidenceBand.verySure,
        ),
      ),
    ]);

    expect(cases, hasLength(1));
    expect(cases.single.problemId, 'bacterial_leaf_blight');
    expect(cases.single.outOfScope, isFalse);
  });

  test('a case whose only inference is out of scope: outOfScope is true', () {
    final cases = CaseHistory.fromEvents([
      event('c1', const CaseOpened(cropId: 'rice', unionId: 'u1')),
      event(
        'c1',
        InferenceRecorded(
          InferenceResult(
            modelVersion: 'model@0.1.0',
            contentVersion: 'fixture-rice@0.1.0',
            candidates: const [Candidate('not_rice_leaf', 0.9)],
            band: ConfidenceBand.dontKnow,
            abstainReason: AbstainReason.outOfScope,
            observedSigns: const [],
            evidenceCount: 1,
          ),
        ),
      ),
      event(
        'c1',
        const DiagnosisPresented(
          problemId: null,
          band: ConfidenceBand.dontKnow,
        ),
      ),
    ]);

    expect(cases.single.problemId, isNull);
    expect(cases.single.band, ConfidenceBand.dontKnow);
    expect(cases.single.outOfScope, isTrue);
  });

  test(
    'an out-of-scope inference followed by a named one: the latest wins',
    () {
      final cases = CaseHistory.fromEvents([
        event('c1', const CaseOpened(cropId: 'rice', unionId: 'u1')),
        event(
          'c1',
          InferenceRecorded(
            InferenceResult(
              modelVersion: 'model@0.1.0',
              contentVersion: 'fixture-rice@0.1.0',
              candidates: const [Candidate('not_rice_leaf', 0.9)],
              band: ConfidenceBand.dontKnow,
              abstainReason: AbstainReason.outOfScope,
              observedSigns: const [],
              evidenceCount: 1,
            ),
          ),
        ),
        event(
          'c1',
          InferenceRecorded(
            InferenceResult(
              modelVersion: 'model@0.1.0',
              contentVersion: 'fixture-rice@0.1.0',
              candidates: const [Candidate('bacterial_leaf_blight', 0.9)],
              band: ConfidenceBand.verySure,
              abstainReason: null,
              observedSigns: const [],
              evidenceCount: 2,
            ),
          ),
        ),
        event(
          'c1',
          const DiagnosisPresented(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.verySure,
          ),
        ),
      ]);

      expect(cases.single.problemId, 'bacterial_leaf_blight');
      expect(cases.single.outOfScope, isFalse);
    },
  );
}
