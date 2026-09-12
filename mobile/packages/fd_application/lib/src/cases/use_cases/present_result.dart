import 'package:fd_domain/fd_domain.dart';

import '../ports/case_event_store.dart';
import 'handle_case_command.dart';

final class PresentedResult {
  const PresentedResult({
    required this.treatment,
    required this.doneSteps,
    this.incidence,
    this.provisional = false,
    this.newFollowUp,
    this.disputed = false,
  });

  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;
  final Incidence? incidence;

  // The farmer stopped the loop before "very sure" (flows §5.5).
  final bool provisional;

  // Set only by the presentation that scheduled the follow-up: the result asks for
  // notification permission then (phase-2b decision P2b-14).
  final FollowUpScheduled? newFollowUp;
  final bool disputed;
}

// Records what the farmer is shown (diagnosis_presented, then treatment_issued and its
// follow-up the first time), then reads the case back from its events (flows §5.7).
// An abstained answer is recorded without a problem: the farmer never sees a ranked
// list below the floor (PRD §10.6).
final class PresentResult {
  const PresentResult({
    required this.cases,
    required this.store,
    this.codec = const EventCodec(),
  });

  final HandleCaseCommand cases;
  final CaseEventStore store;
  final EventCodec codec;

  Future<PresentedResult> call({
    required CaseId caseId,
    required ProfileId profileId,
    required InferenceResult result,
  }) async {
    final outcome = await cases(
      caseId: caseId,
      profileId: profileId,
      command: PresentDiagnosis(
        problemId: result.abstain ? null : result.top.problemId,
        band: result.band,
        presentedAt: cases.clock.now(),
      ),
    );
    final newFollowUp = switch (outcome) {
      CaseUpdated(:final events) => [
        for (final e in events) codec.decode(e),
      ].whereType<FollowUpScheduled>().firstOrNull,
      _ => null,
    };
    final state = CaseDecider.replay([
      for (final e in await store.eventsFor(caseId)) codec.decode(e),
    ]);
    return PresentedResult(
      treatment: state.treatment,
      doneSteps: state.doneSteps,
      incidence: state.incidence,
      provisional:
          state.stopped &&
          !result.abstain &&
          result.band != ConfidenceBand.verySure,
      newFollowUp: newFollowUp,
      disputed: state.disputed,
    );
  }
}
