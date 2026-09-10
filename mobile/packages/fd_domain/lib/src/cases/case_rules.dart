import '../evidence/evidence.dart';

// Case rules that come from the content pack the case is pinned to.
final class CaseRules {
  factory CaseRules({
    int maxExtraAsks = farmerExtraAskCap,
    Set<EvidenceType> modelEligible = const {},
  }) {
    if (maxExtraAsks < 0) {
      throw ArgumentError.value(maxExtraAsks, 'maxExtraAsks', 'must be >= 0');
    }
    // A pack may lower the cap, never raise it (PRD §10.5).
    return CaseRules._(
      maxExtraAsks < farmerExtraAskCap ? maxExtraAsks : farmerExtraAskCap,
      Set.unmodifiable(modelEligible),
    );
  }

  const CaseRules._(this.maxExtraAsks, this.modelEligible);

  static const farmerExtraAskCap = 3;

  final int maxExtraAsks;

  // Evidence types the model may score, as the pack marks them (plan §3.2).
  final Set<EvidenceType> modelEligible;
}
