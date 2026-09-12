import 'package:fd_domain/fd_domain.dart';

import '../ports/case_event_store.dart';
import 'handle_case_command.dart';

final class PresentedResult {
  const PresentedResult({required this.treatment, required this.doneSteps});

  final TreatmentTemplate? treatment;
  final Set<String> doneSteps;
}

// Records what the farmer is shown (diagnosis_presented, and treatment_issued the first
// time), then reads the case's treatment and done steps back from its events
// (flows §5.7). An abstained answer is recorded without a problem: the farmer never
// sees a ranked list below the floor (PRD §10.6).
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
    await cases(
      caseId: caseId,
      profileId: profileId,
      command: PresentDiagnosis(
        problemId: result.abstain ? null : result.top.problemId,
        band: result.band,
        presentedAt: cases.clock.now(),
      ),
    );
    final state = CaseDecider.replay([
      for (final e in await store.eventsFor(caseId)) codec.decode(e),
    ]);
    return PresentedResult(
      treatment: state.treatment,
      doneSteps: state.doneSteps,
    );
  }
}
