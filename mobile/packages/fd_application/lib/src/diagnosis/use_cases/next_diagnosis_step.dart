import 'package:fd_domain/fd_domain.dart';

import '../../cases/use_cases/read_case.dart';
import '../ports/model_registry.dart';

sealed class DiagnosisStep {
  const DiagnosisStep();
}

// One more photo would help: the answer so far, with this ask (rows 13–15).
final class AskForMore extends DiagnosisStep {
  const AskForMore(this.ask);

  final EvidenceAsk ask;
}

// A named answer has settled: how widespread is it? (row 16)
final class CheckIncidence extends DiagnosisStep {
  const CheckIncidence();
}

final class ShowResult extends DiagnosisStep {
  const ShowResult({this.moreAsk});

  // For an answer below the floor, the photo the unsure screen can still ask for
  // (phase-2b decision P2b-7).
  final EvidenceAsk? moreAsk;
}

// Where the photo flow goes after each answer (flows §5.5–5.6; phase-2b P2b-3).
final class NextDiagnosisStep {
  const NextDiagnosisStep({required this.read, required this.models});

  final ReadCase read;
  final ModelRegistry models;

  Future<DiagnosisStep> call(CaseId caseId) async {
    final snapshot = await read(caseId);
    final state = snapshot.state;
    final result = state.latestResult;
    final rules = snapshot.rules;
    if (result == null || rules == null || DescribeScorer.isDescribed(result)) {
      return const ShowResult();
    }
    final outOfScopeId =
        (await models.forVersion(
          snapshot.modelVersion,
        ))?.calibration.outOfScopeId ??
        'not_rice_leaf';
    final policy = rules.evidencePolicy(outOfScopeId: outOfScopeId);
    final next = policy.next(
      result: result,
      extraAsks: state.extraAsks,
      stopped: state.stopped,
    );
    // Incidence only after a named answer: not healthy, abstain or out of scope (P2b-6).
    final named = policy.namedProblems.contains(result.top.problemId);
    if (result.abstain) {
      return ShowResult(
        moreAsk: switch (next) {
          AskFor(:final ask) => ask,
          EnoughEvidence() => null,
        },
      );
    }
    return switch (next) {
      AskFor(:final ask) => AskForMore(ask),
      EnoughEvidence(reason: EnoughReason.notANamedProblem) =>
        const ShowResult(),
      EnoughEvidence() when named && state.incidence == null =>
        const CheckIncidence(),
      EnoughEvidence() => const ShowResult(),
    };
  }
}
