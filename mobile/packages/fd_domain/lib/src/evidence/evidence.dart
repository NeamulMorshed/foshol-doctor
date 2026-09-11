enum EvidenceType {
  leafCloseup('leaf_closeup'),
  lesionMargin('lesion_margin'),
  wholePlant('whole_plant'),
  leafUnderside('leaf_underside'),
  stemBase('stem_base'),
  fieldWide('field_wide'),
  incidencePlant('incidence_plant');

  const EvidenceType(this.wire);

  final String wire;

  static EvidenceType fromWire(String wire) => values.firstWhere(
    (type) => type.wire == wire,
    orElse: () => throw FormatException('unknown evidence type: $wire'),
  );
}

// Why a kept photo failed the quality check (flows §5.2).
enum QualityProblem {
  blurry('blurry'),
  tooDark('too_dark'),
  glare('glare');

  const QualityProblem(this.wire);

  final String wire;

  static QualityProblem fromWire(String wire) => values.firstWhere(
    (problem) => problem.wire == wire,
    orElse: () => throw FormatException('unknown quality problem: $wire'),
  );
}

final class ModelScores {
  const ModelScores({
    required this.modelVersion,
    required this.scores,
    this.observedSigns = const [],
    this.latencyMs = 0,
  });

  factory ModelScores.fromJson(
    Map<String, Object?> json, {
    required String modelVersion,
  }) => ModelScores(
    modelVersion: modelVersion,
    scores: {
      for (final entry in (json['scores']! as Map).entries)
        entry.key as String: (entry.value as num).toDouble(),
    },
    observedSigns: [
      for (final sign in (json['observed_signs'] as List?) ?? const [])
        sign as String,
    ],
  );

  final String modelVersion;
  final Map<String, double> scores;
  final List<String> observedSigns;
  final int latencyMs;
}

final class ScoredEvidence {
  const ScoredEvidence({
    required this.evidenceType,
    required this.scores,
    this.qualityWeight = 1.0,
  });

  final EvidenceType evidenceType;
  final ModelScores scores;
  final double qualityWeight;
}
