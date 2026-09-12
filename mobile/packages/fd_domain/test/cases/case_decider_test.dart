import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

const opened = CaseOpened(cropId: 'rice', unionId: 'u1');
const leaf = EvidenceAdded(evidenceType: EvidenceType.leafCloseup);
const askMargin = EvidenceRequested(evidenceType: EvidenceType.lesionMargin);
const closed = CaseClosed();

CaseDecision when(
  List<CasePayload> given,
  CaseCommand command, {
  CaseRules? rules,
}) => CaseDecider.decide(
  command,
  CaseDecider.replay(given),
  rules ?? CaseRules(),
);

Matcher accepts(List<CasePayload> events) =>
    isA<CaseAccepted>().having((d) => d.events, 'events', events);

Matcher rejects(CaseRejection reason) =>
    isA<CaseRejected>().having((d) => d.reason, 'reason', reason);

const openCase = OpenCase(cropId: 'rice', unionId: 'u1');
const addLeaf = AddEvidence(evidenceType: EvidenceType.leafCloseup);
const requestMargin = RequestEvidence(evidenceType: EvidenceType.lesionMargin);
const closeCase = CloseCase();

final someScores = ModelScores(
  modelVersion: 'placeholder-0.1.0',
  scores: {'bacterial_leaf_blight': 0.6, 'brown_spot': 0.4},
);
const marginPhoto = EvidenceAdded(evidenceType: EvidenceType.lesionMargin);
final presentedAt = DateTime.utc(2026, 9, 28, 8);

InferenceResult inference({AbstainReason? abstain}) => InferenceResult(
  modelVersion: 'placeholder-0.1.0',
  contentVersion: 'fixture-rice@0.1.0',
  candidates: const [Candidate('bacterial_leaf_blight', 0.6)],
  band: abstain == null ? ConfidenceBand.unsure : ConfidenceBand.dontKnow,
  abstainReason: abstain,
  observedSigns: const [],
  evidenceCount: 1,
);

const namedShown = DiagnosisPresented(
  problemId: 'bacterial_leaf_blight',
  band: ConfidenceBand.fairlySure,
);
final followUp = FollowUpScheduled(
  treatmentId: 'blb_standard',
  dueOn: DateTime.utc(2026, 10, 1),
);

void main() {
  group('opening', () {
    test('a new case opens', () {
      expect(when([], openCase), accepts([opened]));
    });

    test('a case opens only once', () {
      expect(when([opened], openCase), rejects(CaseRejection.alreadyOpened));
      expect(
        when([opened, closed], openCase),
        rejects(CaseRejection.alreadyOpened),
      );
    });

    test('every other command needs an open case', () {
      for (final command in [addLeaf, requestMargin, closeCase]) {
        expect(when([], command), rejects(CaseRejection.notOpen));
      }
    });
  });

  group('an open case', () {
    test('accepts evidence', () {
      expect(when([opened], addLeaf), accepts([leaf]));
    });

    test('accepts an extra evidence ask', () {
      expect(when([opened, leaf], requestMargin), accepts([askMargin]));
    });

    test('closes', () {
      expect(when([opened, leaf], closeCase), accepts([closed]));
    });
  });

  group('a closed case', () {
    test('accepts nothing more', () {
      for (final command in [addLeaf, requestMargin, closeCase]) {
        expect(
          when([opened, leaf, closed], command),
          rejects(CaseRejection.closed),
        );
      }
    });
  });

  group('the extra-ask cap', () {
    // Distinct evidence types: a repeated ask for the still-outstanding lesionMargin
    // photo would now be deduped by the evidence loop (F1), so the cap here is
    // exercised across three different asks, as it would be for a real case.
    const askWholePlant = EvidenceRequested(
      evidenceType: EvidenceType.wholePlant,
    );
    const askLeafUnderside = EvidenceRequested(
      evidenceType: EvidenceType.leafUnderside,
    );
    const askStemBase = EvidenceRequested(evidenceType: EvidenceType.stemBase);

    test('allows the third extra ask', () {
      expect(
        when([opened, askWholePlant, askLeafUnderside], requestMargin),
        accepts([askMargin]),
      );
    });

    test('refuses a fourth extra ask', () {
      expect(
        when([
          opened,
          askWholePlant,
          askLeafUnderside,
          askStemBase,
        ], requestMargin),
        rejects(CaseRejection.extraAskCapReached),
      );
    });

    test('follows a lower cap from the pack', () {
      expect(
        when(
          [opened, askWholePlant],
          requestMargin,
          rules: CaseRules(maxExtraAsks: 1),
        ),
        rejects(CaseRejection.extraAskCapReached),
      );
    });

    test('does not count the evidence itself as an ask', () {
      expect(
        when([opened, leaf, leaf, leaf, leaf], requestMargin),
        accepts([askMargin]),
      );
    });
  });

  group('replay', () {
    test('folds past events into the case state', () {
      final state = CaseDecider.replay([opened, leaf, askMargin, leaf]);
      expect(state.status, CaseStatus.open);
      expect(state.evidenceCount, 2);
      expect(state.extraAsks, 1);
    });

    test('starts from a case that is not opened', () {
      expect(CaseDecider.replay([]).status, CaseStatus.notOpened);
    });

    test('ignores events whose payload is not typed yet', () {
      final before = CaseDecider.replay([opened, leaf]);
      final after = CaseDecider.replay([
        opened,
        leaf,
        const UntypedPayload(CaseEventType.actionTaken, {'step': 1}),
      ]);
      expect(after.status, before.status);
      expect(after.evidenceCount, before.evidenceCount);
      expect(after.extraAsks, before.extraAsks);
    });
  });

  group('the evidence loop', () {
    test(
      'asking again for the photo already asked for records nothing (F1)',
      () {
        expect(when([opened, askMargin], requestMargin), accepts([]));
        expect(
          CaseDecider.replay([opened, askMargin]).extraAsks,
          1,
          reason: 'the repeated ask spends none of the three',
        );
      },
    );

    test('skipping answers the outstanding ask and stops the loop', () {
      expect(
        when([opened, askMargin], const SkipEvidence()),
        accepts([
          const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
        ]),
      );
      final state = CaseDecider.replay([
        opened,
        askMargin,
        const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
      ]);
      expect(state.stopped, isTrue);
      expect(state.outstandingAsk, isNull);
    });

    test(
      'there is nothing to skip once the photo arrives, or before any ask',
      () {
        expect(
          when([opened], const SkipEvidence()),
          rejects(CaseRejection.noOutstandingAsk),
        );
        expect(
          when([opened, askMargin, marginPhoto], const SkipEvidence()),
          rejects(CaseRejection.noOutstandingAsk),
        );
      },
    );

    test('asking again after stopping resumes the loop', () {
      final state = CaseDecider.replay([
        opened,
        askMargin,
        const EvidenceSkipped(evidenceType: EvidenceType.lesionMargin),
        askMargin,
      ]);
      expect(state.stopped, isFalse);
    });

    test('scored photos and the latest decision build up in the state', () {
      final state = CaseDecider.replay([
        opened,
        EvidenceAdded(
          evidenceType: EvidenceType.leafCloseup,
          modelScores: someScores,
        ),
        leaf,
        EvidenceAdded(
          evidenceType: EvidenceType.lesionMargin,
          modelScores: someScores,
          qualityWeight: 0.5,
        ),
        InferenceRecorded(inference()),
      ]);
      expect([for (final s in state.scored) s.qualityWeight], [1.0, 0.5]);
      expect(state.evidenceCount, 3);
      expect(state.latestResult, inference());
    });

    test('out-of-scope results are counted (row 19)', () {
      final oos = InferenceRecorded(
        inference(abstain: AbstainReason.outOfScope),
      );
      expect(CaseDecider.replay([opened, oos, oos]).outOfScopeCount, 2);
      expect(
        CaseDecider.replay([
          opened,
          oos,
          InferenceRecorded(inference()),
        ]).outOfScopeCount,
        1,
      );
    });

    test('an inference is recorded on an open case', () {
      expect(
        when([opened], RecordInference(inference())),
        accepts([InferenceRecorded(inference())]),
      );
    });
  });

  group('incidence', () {
    test('is recorded once', () {
      final some = IncidenceRecorded(Incidence(checked: 4, affected: 3));
      expect(when([opened], RecordIncidence(some.incidence)), accepts([some]));
      expect(
        when([opened, some], const RecordIncidence(Incidence.skipped())),
        rejects(CaseRejection.incidenceAlreadyRecorded),
      );
    });
  });

  group('the describe path', () {
    test('keeps each answer, in order', () {
      const answers = [
        ContextAnswered.part('leaf'),
        ContextAnswered.symptom('margin_streaks'),
        ContextAnswered.question('spread_fast', answer: true),
      ];
      for (final answer in answers) {
        expect(when([opened], AnswerContext(answer)), accepts([answer]));
      }
      expect(CaseDecider.replay([opened, ...answers]).answers, answers);
    });
  });

  group('a dispute', () {
    test('is about the named diagnosis the farmer was shown', () {
      expect(
        when([opened, namedShown], const RaiseDispute()),
        accepts([
          const DisputeRaised(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.fairlySure,
          ),
        ]),
      );
    });

    test('needs a named diagnosis, and is raised once', () {
      const abstained = DiagnosisPresented(
        problemId: null,
        band: ConfidenceBand.dontKnow,
      );
      expect(
        when([opened], const RaiseDispute()),
        rejects(CaseRejection.nothingToDispute),
      );
      expect(
        when([opened, abstained], const RaiseDispute()),
        rejects(CaseRejection.nothingToDispute),
      );
      expect(
        when([
          opened,
          namedShown,
          const DisputeRaised(
            problemId: 'bacterial_leaf_blight',
            band: ConfidenceBand.fairlySure,
          ),
        ], const RaiseDispute()),
        rejects(CaseRejection.alreadyDisputed),
      );
    });
  });

  group('an outcome', () {
    test('"worse" is recorded and the case stays open for a person', () {
      expect(
        when([opened, followUp], const RecordOutcome(Outcome.worse)),
        accepts([
          const OutcomeRecorded(
            outcome: Outcome.worse,
            treatmentId: 'blb_standard',
          ),
        ]),
      );
    });

    test('the other answers close the case', () {
      for (final outcome in [
        Outcome.resolved,
        Outcome.improving,
        Outcome.noChange,
      ]) {
        expect(
          when([opened, followUp], RecordOutcome(outcome)),
          accepts([
            OutcomeRecorded(outcome: outcome, treatmentId: 'blb_standard'),
            closed,
          ]),
          reason: outcome.wire,
        );
      }
    });

    test('needs a follow-up, and is recorded once (F1)', () {
      expect(
        when([opened], const RecordOutcome(Outcome.worse)),
        rejects(CaseRejection.noFollowUp),
      );
      expect(
        when([
          opened,
          followUp,
          const OutcomeRecorded(
            outcome: Outcome.worse,
            treatmentId: 'blb_standard',
          ),
        ], const RecordOutcome(Outcome.worse)),
        rejects(CaseRejection.outcomeAlreadyRecorded),
      );
    });
  });

  test(
    'a case opened from a "no change" follow-up remembers the earlier case',
    () {
      const earlier = CaseId('01920000-0000-7000-8000-0000000000c2');
      expect(
        when(
          [],
          const OpenCase(cropId: 'rice', unionId: 'u1', followsCaseId: earlier),
        ),
        accepts([
          const CaseOpened(
            cropId: 'rice',
            unionId: 'u1',
            followsCaseId: earlier,
          ),
        ]),
      );
      expect(
        CaseDecider.replay([
          const CaseOpened(
            cropId: 'rice',
            unionId: 'u1',
            followsCaseId: earlier,
          ),
        ]).followsCaseId,
        earlier,
      );
    },
  );
}
