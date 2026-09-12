import '../decision/describe_scorer.dart';
import '../decision/evidence_policy.dart';
import '../evidence/evidence.dart';
import '../treatment/treatment.dart';

// Case rules that come from the content pack the case is pinned to.
final class CaseRules {
  factory CaseRules({
    int maxExtraAsks = farmerExtraAskCap,
    Set<EvidenceType> modelEligible = const {},
    Iterable<TreatmentTemplate> treatments = const [],
    Iterable<EvidenceAsk> asks = const [],
    EvidenceAsk? defaultAsk,
    DescribeRules? describe,
    Iterable<String> problemIds = const [],
  }) {
    if (maxExtraAsks < 0) {
      throw ArgumentError.value(maxExtraAsks, 'maxExtraAsks', 'must be >= 0');
    }
    final byProblem = <String, TreatmentTemplate>{};
    for (final treatment in treatments) {
      if (byProblem.containsKey(treatment.problemId)) {
        throw ArgumentError('two treatments for ${treatment.problemId}');
      }
      byProblem[treatment.problemId] = treatment;
    }
    // An ask for a shot the model can't score adds a step without adding certainty
    // (phase-2b P2b-4). The pack validator refuses it too.
    for (final ask in [...asks, ?defaultAsk]) {
      if (!modelEligible.contains(ask.evidenceType)) {
        throw ArgumentError(
          'ask for ${ask.evidenceType.wire}, which the model does not score',
        );
      }
    }
    // A pack may lower the cap, never raise it (PRD §10.5).
    return CaseRules._(
      maxExtraAsks < farmerExtraAskCap ? maxExtraAsks : farmerExtraAskCap,
      Set.unmodifiable(modelEligible),
      Map.unmodifiable(byProblem),
      List.unmodifiable(asks),
      defaultAsk,
      describe,
      Set.unmodifiable(problemIds),
    );
  }

  const CaseRules._(
    this.maxExtraAsks,
    this.modelEligible,
    this._treatments,
    this.asks,
    this.defaultAsk,
    this.describe,
    this.problemIds,
  );

  static const farmerExtraAskCap = 3;

  final int maxExtraAsks;

  // Evidence types the model may score, as the pack marks them (plan §3.2).
  final Set<EvidenceType> modelEligible;

  final Map<String, TreatmentTemplate> _treatments;

  // The extra photos the engine can ask for (rules/evidence_policy.yaml).
  final List<EvidenceAsk> asks;
  final EvidenceAsk? defaultAsk;

  // Null when the pack has no describe rules.
  final DescribeRules? describe;

  // The pack's problem_ids, including healthy and the out-of-scope class.
  final Set<String> problemIds;

  // The pack's treatment for a problem; null when it has none (e.g. healthy).
  TreatmentTemplate? treatmentFor(String problemId) => _treatments[problemId];

  EvidencePolicy evidencePolicy({required String outOfScopeId}) =>
      EvidencePolicy(
        maxExtraAsks: maxExtraAsks,
        asks: asks,
        defaultAsk: defaultAsk,
        namedProblems: {
          for (final id in problemIds)
            if (id != healthyProblemId && id != outOfScopeId) id,
        },
      );
}
