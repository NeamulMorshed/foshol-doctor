enum ConfidenceBand {
  verySure('very_sure'),
  fairlySure('fairly_sure'),
  unsure('unsure'),
  dontKnow('dont_know');

  const ConfidenceBand(this.wire);

  final String wire;

  static ConfidenceBand fromWire(String wire) => values.firstWhere(
    (band) => band.wire == wire,
    orElse: () => throw FormatException('unknown confidence band: $wire'),
  );
}

enum AbstainReason {
  belowClassFloor('below_class_floor'),
  outOfScope('out_of_scope');

  const AbstainReason(this.wire);

  final String wire;
}

final class Candidate {
  const Candidate(this.problemId, this.score);

  final String problemId;
  final double score;
}

final class InferenceResult {
  const InferenceResult({
    required this.modelVersion,
    required this.contentVersion,
    required this.candidates,
    required this.band,
    required this.abstainReason,
    required this.observedSigns,
    required this.evidenceCount,
  });

  static const contractVersion = '1.0.0';

  final String modelVersion;
  final String contentVersion;
  final List<Candidate> candidates;
  final ConfidenceBand band;
  final AbstainReason? abstainReason;
  final List<String> observedSigns;
  final int evidenceCount;

  bool get abstain => abstainReason != null;

  Candidate get top => candidates.first;

  Map<String, Object?> toJson() => {
    'contract_version': contractVersion,
    'model_version': modelVersion,
    'content_version': contentVersion,
    'candidates': [
      for (final c in candidates) {'problem_id': c.problemId, 'score': c.score},
    ],
    'band': band.wire,
    'abstain': abstain,
    'abstain_reason': abstainReason?.wire,
    'observed_signs': observedSigns,
    'evidence_count': evidenceCount,
  };
}
