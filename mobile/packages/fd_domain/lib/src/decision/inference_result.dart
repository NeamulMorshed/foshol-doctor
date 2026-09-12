import '../list_equality.dart';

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

  static AbstainReason fromWire(String wire) => values.firstWhere(
    (reason) => reason.wire == wire,
    orElse: () => throw FormatException('unknown abstain reason: $wire'),
  );
}

final class Candidate {
  const Candidate(this.problemId, this.score);

  final String problemId;
  final double score;

  @override
  bool operator ==(Object other) =>
      other is Candidate &&
      other.problemId == problemId &&
      other.score == score;

  @override
  int get hashCode => Object.hash(problemId, score);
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

  // An inference_recorded payload (contracts/inference/v1).
  factory InferenceResult.fromJson(Map<String, Object?> json) {
    if (json['contract_version'] != contractVersion) {
      throw FormatException(
        'unsupported inference contract: ${json['contract_version']}',
      );
    }
    final reason = json['abstain_reason'];
    return InferenceResult(
      modelVersion: json['model_version']! as String,
      contentVersion: json['content_version']! as String,
      candidates: [
        for (final c in json['candidates']! as List)
          Candidate(
            (c as Map)['problem_id']! as String,
            (c['score']! as num).toDouble(),
          ),
      ],
      band: ConfidenceBand.fromWire(json['band']! as String),
      abstainReason: reason == null
          ? null
          : AbstainReason.fromWire(reason as String),
      observedSigns: (json['observed_signs']! as List).cast<String>(),
      evidenceCount: json['evidence_count']! as int,
    );
  }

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

  @override
  bool operator ==(Object other) =>
      other is InferenceResult &&
      other.modelVersion == modelVersion &&
      other.contentVersion == contentVersion &&
      listEquals(other.candidates, candidates) &&
      other.band == band &&
      other.abstainReason == abstainReason &&
      listEquals(other.observedSigns, observedSigns) &&
      other.evidenceCount == evidenceCount;

  @override
  int get hashCode => Object.hash(
    modelVersion,
    contentVersion,
    Object.hashAll(candidates),
    band,
    abstainReason,
    Object.hashAll(observedSigns),
    evidenceCount,
  );
}
