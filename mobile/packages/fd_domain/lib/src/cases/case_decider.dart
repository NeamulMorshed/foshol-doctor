import '../decision/inference_result.dart';
import '../events/case_payload.dart';
import '../evidence/evidence.dart';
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
  });

  final CaseStatus status;
  final int evidenceCount;
  final int extraAsks;

  // The treatment issued in this case, resolved from its pinned pack (plan §3.2).
  final TreatmentTemplate? treatment;

  // Keys of the issued treatment's steps the farmer marked done.
  final Set<String> doneSteps;

  CaseState copyWith({
    CaseStatus? status,
    int? evidenceCount,
    int? extraAsks,
    TreatmentTemplate? treatment,
    Set<String>? doneSteps,
  }) => CaseState(
    status: status ?? this.status,
    evidenceCount: evidenceCount ?? this.evidenceCount,
    extraAsks: extraAsks ?? this.extraAsks,
    treatment: treatment ?? this.treatment,
    doneSteps: doneSteps ?? this.doneSteps,
  );
}

sealed class CaseCommand {
  const CaseCommand();
}

final class OpenCase extends CaseCommand {
  const OpenCase({required this.cropId, required this.unionId, this.fieldId});

  final String cropId;
  final String unionId;
  final FieldId? fieldId;
}

final class AddEvidence extends CaseCommand {
  const AddEvidence({required this.evidenceType});

  final EvidenceType evidenceType;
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
  const PresentDiagnosis({required this.problemId, required this.band});

  // Null when the app abstained.
  final String? problemId;
  final ConfidenceBand band;
}

final class TakeAction extends CaseCommand {
  const TakeAction({required this.stepKey});

  final String stepKey;
}

final class CloseCase extends CaseCommand {
  const CloseCase();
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
        CaseOpened() => state.copyWith(status: CaseStatus.open),
        EvidenceAdded() => state.copyWith(
          evidenceCount: state.evidenceCount + 1,
        ),
        EvidenceRequested() => state.copyWith(extraAsks: state.extraAsks + 1),
        TreatmentIssued(:final treatment) => state.copyWith(
          treatment: treatment,
          doneSteps: const {},
        ),
        ActionTaken(:final stepKey) => state.copyWith(
          doneSteps: {...state.doneSteps, stepKey},
        ),
        CaseClosed() => state.copyWith(status: CaseStatus.closed),
        QualityCheckFailed() || DiagnosisPresented() => state,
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
      CaseOpened(cropId: c.cropId, unionId: c.unionId, fieldId: c.fieldId),
    ]),
    (OpenCase(), _) => const CaseRejected(CaseRejection.alreadyOpened),
    (_, CaseStatus.notOpened) => const CaseRejected(CaseRejection.notOpen),
    (_, CaseStatus.closed) => const CaseRejected(CaseRejection.closed),
    (AddEvidence c, _) => CaseAccepted([
      EvidenceAdded(evidenceType: c.evidenceType),
    ]),
    (RequestEvidence(), _) when state.extraAsks >= rules.maxExtraAsks =>
      const CaseRejected(CaseRejection.extraAskCapReached),
    (RequestEvidence c, _) => CaseAccepted([
      EvidenceRequested(evidenceType: c.evidenceType),
    ]),
    (RecordQualityFailure c, _) => CaseAccepted([
      QualityCheckFailed(evidenceType: c.evidenceType, reasons: c.reasons),
    ]),
    (PresentDiagnosis c, _) => CaseAccepted([
      DiagnosisPresented(problemId: c.problemId, band: c.band),
      if (_toIssue(c, state, rules) case final treatment?)
        TreatmentIssued(treatment),
    ]),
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
