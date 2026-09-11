import '../evidence/evidence.dart';
import '../treatment/treatment.dart';

// Case rules that come from the content pack the case is pinned to.
final class CaseRules {
  factory CaseRules({
    int maxExtraAsks = farmerExtraAskCap,
    Set<EvidenceType> modelEligible = const {},
    Iterable<TreatmentTemplate> treatments = const [],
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
    // A pack may lower the cap, never raise it (PRD §10.5).
    return CaseRules._(
      maxExtraAsks < farmerExtraAskCap ? maxExtraAsks : farmerExtraAskCap,
      Set.unmodifiable(modelEligible),
      Map.unmodifiable(byProblem),
    );
  }

  const CaseRules._(this.maxExtraAsks, this.modelEligible, this._treatments);

  static const farmerExtraAskCap = 3;

  final int maxExtraAsks;

  // Evidence types the model may score, as the pack marks them (plan §3.2).
  final Set<EvidenceType> modelEligible;

  final Map<String, TreatmentTemplate> _treatments;

  // The pack's treatment for a problem; null when it has none (e.g. healthy).
  TreatmentTemplate? treatmentFor(String problemId) => _treatments[problemId];
}
