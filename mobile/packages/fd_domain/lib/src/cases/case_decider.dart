import '../decision/incidence.dart';
import '../decision/inference_result.dart';
import '../events/case_payload.dart';
import '../evidence/evidence.dart';
import '../follow_up/calendar.dart';
import '../ids.dart';
import '../treatment/treatment.dart';
import 'case_rules.dart';

enum CaseStatus { notOpened, open, closed }

final class CaseState {
  const CaseState({
    this.status = CaseStatus.notOpened,
    this.evidenceCount = 0,
    this.extraAsks = 0,
    this.treatment,
    this.doneSteps = const {},
    this.scored = const [],
    this.latestResult,
    this.outOfScopeCount = 0,
    this.outstandingAsk,
    this.stopped = false,
    this.incidence,
    this.presented,
    this.disputed = false,
    this.followUp,
    this.outcome,
    this.answers = const [],
    this.followsCaseId,
  });

  final CaseStatus status;
  final int evidenceCount;
  final int extraAsks;

  // The treatment issued in this case, resolved from its pinned pack (plan §3.2).
  final TreatmentTemplate? treatment;

  // Keys of the issued treatment's steps the farmer marked done.
  final Set<String> doneSteps;

  // Every photo with stored raw scores, in order (phase-2b decision P2b-2).
  final List<ScoredEvidence> scored;
  final InferenceResult? latestResult;

  // A second out-of-scope result sends the farmer to a person (row 19).
  final int outOfScopeCount;

  // The photo the engine asked for and hasn't got yet.
  final EvidenceType? outstandingAsk;

  // The farmer said "থাক" (flows §5.5).
  final bool stopped;
  final Incidence? incidence;

  // The last diagnosis the farmer was shown.
  final DiagnosisPresented? presented;
  final bool disputed;
  final FollowUpScheduled? followUp;
  final Outcome? outcome;

  // The describe path's answers, in order.
  final List<ContextAnswered> answers;
  final CaseId? followsCaseId;

  CaseState copyWith({
    CaseStatus? status,
    int? evidenceCount,
    int? extraAsks,
    TreatmentTemplate? treatment,
    Set<String>? doneSteps,
    List<ScoredEvidence>? scored,
    InferenceResult? latestResult,
    int? outOfScopeCount,
    EvidenceType? outstandingAsk,
    bool clearOutstandingAsk = false,
    bool? stopped,
    Incidence? incidence,
    DiagnosisPresented? presented,
    bool? disputed,
    FollowUpScheduled? followUp,
    Outcome? outcome,
    List<ContextAnswered>? answers,
    CaseId? followsCaseId,
  }) => CaseState(
    status: status ?? this.status,
    evidenceCount: evidenceCount ?? this.evidenceCount,
    extraAsks: extraAsks ?? this.extraAsks,
    treatment: treatment ?? this.treatment,
    doneSteps: doneSteps ?? this.doneSteps,
    scored: scored ?? this.scored,
    latestResult: latestResult ?? this.latestResult,
    outOfScopeCount: outOfScopeCount ?? this.outOfScopeCount,
    outstandingAsk: clearOutstandingAsk
        ? null
        : outstandingAsk ?? this.outstandingAsk,
    stopped: stopped ?? this.stopped,
    incidence: incidence ?? this.incidence,
    presented: presented ?? this.presented,
    disputed: disputed ?? this.disputed,
    followUp: followUp ?? this.followUp,
    outcome: outcome ?? this.outcome,
    answers: answers ?? this.answers,
    followsCaseId: followsCaseId ?? this.followsCaseId,
  );
}

sealed class CaseCommand {
  const CaseCommand();
}

final class OpenCase extends CaseCommand {
  const OpenCase({
    required this.cropId,
    required this.unionId,
    this.fieldId,
    this.followsCaseId,
  });

  final String cropId;
  final String unionId;
  final FieldId? fieldId;
  final CaseId? followsCaseId;
}

final class AddEvidence extends CaseCommand {
  const AddEvidence({
    required this.evidenceType,
    this.modelScores,
    this.qualityWeight = 1.0,
  });

  final EvidenceType evidenceType;
  final ModelScores? modelScores;
  final double qualityWeight;
}

final class RequestEvidence extends CaseCommand {
  const RequestEvidence({required this.evidenceType});

  final EvidenceType evidenceType;
}

final class RecordQualityFailure extends CaseCommand {
  const RecordQualityFailure({
    required this.evidenceType,
    required this.reasons,
  });

  final EvidenceType evidenceType;
  final List<QualityProblem> reasons;
}

final class PresentDiagnosis extends CaseCommand {
  const PresentDiagnosis({
    required this.problemId,
    required this.band,
    required this.presentedAt,
  });

  // Null when the app abstained.
  final String? problemId;
  final ConfidenceBand band;

  // When the farmer saw it: the follow-up counts its days from here.
  final DateTime presentedAt;
}

final class TakeAction extends CaseCommand {
  const TakeAction({required this.stepKey});

  final String stepKey;
}

final class CloseCase extends CaseCommand {
  const CloseCase();
}

// "থাক": the farmer stops at the outstanding ask.
final class SkipEvidence extends CaseCommand {
  const SkipEvidence();
}

final class RecordInference extends CaseCommand {
  const RecordInference(this.result);

  final InferenceResult result;
}

final class RecordIncidence extends CaseCommand {
  const RecordIncidence(this.incidence);

  final Incidence incidence;
}

final class AnswerContext extends CaseCommand {
  const AnswerContext(this.answer);

  final ContextAnswered answer;
}

final class RaiseDispute extends CaseCommand {
  const RaiseDispute();
}

final class RecordOutcome extends CaseCommand {
  const RecordOutcome(this.outcome);

  final Outcome outcome;
}

enum CaseRejection {
  alreadyOpened,
  notOpen,
  closed,
  extraAskCapReached,
  noTreatment,
  unknownStep,
  stepAlreadyDone,
  needsWorkerConfirmation,
  noOutstandingAsk,
  incidenceAlreadyRecorded,
  nothingToDispute,
  alreadyDisputed,
  noFollowUp,
  outcomeAlreadyRecorded,
}

sealed class CaseDecision {
  const CaseDecision();
}

final class CaseAccepted extends CaseDecision {
  const CaseAccepted(this.events);

  final List<CasePayload> events;
}

final class CaseRejected extends CaseDecision {
  const CaseRejected(this.reason);

  final CaseRejection reason;
}

// The case aggregate as a pure decider: replay past events into state, then
// decide which new events a command produces (amendment-01 rev 2 §3.6).
abstract final class CaseDecider {
  static CaseState evolve(CaseState state, CasePayload event) =>
      switch (event) {
        CaseOpened(:final followsCaseId) => state.copyWith(
          status: CaseStatus.open,
          followsCaseId: followsCaseId,
        ),
        EvidenceAdded() => state.copyWith(
          evidenceCount: state.evidenceCount + 1,
          scored: [...state.scored, ?event.scored],
          clearOutstandingAsk: true,
        ),
        // Asking again after "থাক" resumes the loop.
        EvidenceRequested(:final evidenceType) => state.copyWith(
          extraAsks: state.extraAsks + 1,
          outstandingAsk: evidenceType,
          stopped: false,
        ),
        EvidenceSkipped() => state.copyWith(
          stopped: true,
          clearOutstandingAsk: true,
        ),
        InferenceRecorded(:final result) => state.copyWith(
          latestResult: result,
          outOfScopeCount:
              state.outOfScopeCount +
              (result.abstainReason == AbstainReason.outOfScope ? 1 : 0),
        ),
        IncidenceRecorded(:final incidence) => state.copyWith(
          incidence: incidence,
        ),
        ContextAnswered() => state.copyWith(answers: [...state.answers, event]),
        DiagnosisPresented() => state.copyWith(presented: event),
        DisputeRaised() => state.copyWith(disputed: true),
        TreatmentIssued(:final treatment) => state.copyWith(
          treatment: treatment,
          doneSteps: const {},
        ),
        ActionTaken(:final stepKey) => state.copyWith(
          doneSteps: {...state.doneSteps, stepKey},
        ),
        FollowUpScheduled() => state.copyWith(followUp: event),
        OutcomeRecorded(:final outcome) => state.copyWith(outcome: outcome),
        CaseClosed() => state.copyWith(status: CaseStatus.closed),
        QualityCheckFailed() => state,
        ConsentGranted() || ConsentWithdrawn() => state,
        UntypedPayload() => state,
      };

  static CaseState replay(Iterable<CasePayload> events) =>
      events.fold(const CaseState(), evolve);

  static CaseDecision decide(
    CaseCommand command,
    CaseState state,
    CaseRules rules,
  ) => switch ((command, state.status)) {
    (OpenCase c, CaseStatus.notOpened) => CaseAccepted([
      CaseOpened(
        cropId: c.cropId,
        unionId: c.unionId,
        fieldId: c.fieldId,
        followsCaseId: c.followsCaseId,
      ),
    ]),
    (OpenCase(), _) => const CaseRejected(CaseRejection.alreadyOpened),
    (_, CaseStatus.notOpened) => const CaseRejected(CaseRejection.notOpen),
    (_, CaseStatus.closed) => const CaseRejected(CaseRejection.closed),
    (AddEvidence c, _) => CaseAccepted([
      EvidenceAdded(
        evidenceType: c.evidenceType,
        modelScores: c.modelScores,
        qualityWeight: c.qualityWeight,
      ),
    ]),
    // A screen built twice mustn't spend two of the farmer's three asks (F1).
    (RequestEvidence c, _) when state.outstandingAsk == c.evidenceType =>
      const CaseAccepted([]),
    (RequestEvidence(), _) when state.extraAsks >= rules.maxExtraAsks =>
      const CaseRejected(CaseRejection.extraAskCapReached),
    (RequestEvidence c, _) => CaseAccepted([
      EvidenceRequested(evidenceType: c.evidenceType),
    ]),
    (SkipEvidence(), _) => switch (state.outstandingAsk) {
      final type? => CaseAccepted([EvidenceSkipped(evidenceType: type)]),
      null => const CaseRejected(CaseRejection.noOutstandingAsk),
    },
    (RecordInference c, _) => CaseAccepted([InferenceRecorded(c.result)]),
    (RecordIncidence(), _) when state.incidence != null => const CaseRejected(
      CaseRejection.incidenceAlreadyRecorded,
    ),
    (RecordIncidence c, _) => CaseAccepted([IncidenceRecorded(c.incidence)]),
    (AnswerContext c, _) => CaseAccepted([c.answer]),
    (RecordQualityFailure c, _) => CaseAccepted([
      QualityCheckFailed(evidenceType: c.evidenceType, reasons: c.reasons),
    ]),
    (PresentDiagnosis c, _) => CaseAccepted([
      DiagnosisPresented(problemId: c.problemId, band: c.band),
      if (_toIssue(c, state, rules) case final treatment?) ...[
        TreatmentIssued(treatment),
        // Counted in Dhaka days from when the farmer saw it (phase-2b P2b-11).
        FollowUpScheduled(
          treatmentId: treatment.treatmentId,
          dueOn: dhakaDate(
            c.presentedAt,
          ).add(Duration(days: treatment.followUpDays)),
        ),
      ],
    ]),
    (RaiseDispute(), _) when state.disputed => const CaseRejected(
      CaseRejection.alreadyDisputed,
    ),
    (RaiseDispute(), _) => switch (state.presented) {
      DiagnosisPresented(problemId: final id?, :final band)
          when band != ConfidenceBand.dontKnow =>
        CaseAccepted([DisputeRaised(problemId: id, band: band)]),
      _ => const CaseRejected(CaseRejection.nothingToDispute),
    },
    (RecordOutcome(), _) when state.outcome != null => const CaseRejected(
      CaseRejection.outcomeAlreadyRecorded,
    ),
    // "Worse" keeps the case open for the person who picks it up (phase-2b P2b-12).
    (RecordOutcome c, _) => switch (state.followUp) {
      final followUp? => CaseAccepted([
        OutcomeRecorded(outcome: c.outcome, treatmentId: followUp.treatmentId),
        if (c.outcome != Outcome.worse) const CaseClosed(),
      ]),
      null => const CaseRejected(CaseRejection.noFollowUp),
    },
    (TakeAction c, _) => _takeAction(c, state),
    (CloseCase(), _) => const CaseAccepted([CaseClosed()]),
  };

  // The pack treatment for the presented problem, unless it's already issued. An
  // abstained diagnosis gets none (PRD §10.6).
  static TreatmentTemplate? _toIssue(
    PresentDiagnosis command,
    CaseState state,
    CaseRules rules,
  ) {
    final problemId = command.problemId;
    if (problemId == null || command.band == ConfidenceBand.dontKnow) {
      return null;
    }
    final treatment = rules.treatmentFor(problemId);
    if (treatment == null ||
        state.treatment?.treatmentId == treatment.treatmentId) {
      return null;
    }
    return treatment;
  }

  static CaseDecision _takeAction(TakeAction command, CaseState state) {
    final treatment = state.treatment;
    if (treatment == null) return const CaseRejected(CaseRejection.noTreatment);
    final step = treatment.step(command.stepKey);
    if (step == null) return const CaseRejected(CaseRejection.unknownStep);
    // Phase 2 unlocks these with the reviewer's chemical_step_confirmed (plan §6.3).
    if (step.requiresWorkerConfirmation) {
      return const CaseRejected(CaseRejection.needsWorkerConfirmation);
    }
    if (state.doneSteps.contains(command.stepKey)) {
      return const CaseRejected(CaseRejection.stepAlreadyDone);
    }
    return CaseAccepted([
      ActionTaken(treatmentId: treatment.treatmentId, stepKey: command.stepKey),
    ]);
  }
}
