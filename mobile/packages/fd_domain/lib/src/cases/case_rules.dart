// Case rules that come from the content pack the case is pinned to.
final class CaseRules {
  factory CaseRules({int maxExtraAsks = farmerExtraAskCap}) {
    if (maxExtraAsks < 0) {
      throw ArgumentError.value(maxExtraAsks, 'maxExtraAsks', 'must be >= 0');
    }
    // A pack may lower the cap, never raise it (PRD §10.5).
    return CaseRules._(
      maxExtraAsks < farmerExtraAskCap ? maxExtraAsks : farmerExtraAskCap,
    );
  }

  const CaseRules._(this.maxExtraAsks);

  static const farmerExtraAskCap = 3;

  final int maxExtraAsks;
}
