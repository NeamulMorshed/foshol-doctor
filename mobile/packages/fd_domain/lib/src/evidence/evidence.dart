import '../list_equality.dart';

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

  // The evidence_added payload's model_scores (phase-2b decision P2b-2).
  factory ModelScores.fromPayload(Map<String, Object?> json) =>
      ModelScores.fromJson(
        json,
        modelVersion: switch (json['model_version']) {
          final String version => version,
          _ => throw const FormatException(
            'model_scores.model_version must be a string',
          ),
        },
      );

  final String modelVersion;
  final Map<String, double> scores;
  final List<String> observedSigns;
  final int latencyMs;

  Map<String, Object?> toJson() => {
    'model_version': modelVersion,
    'scores': scores,
    'observed_signs': observedSigns,
  };

  // latencyMs is a measurement, not part of the scores.
  @override
  bool operator ==(Object other) =>
      other is ModelScores &&
      other.modelVersion == modelVersion &&
      mapEquals(other.scores, scores) &&
      listEquals(other.observedSigns, observedSigns);

  @override
  int get hashCode => Object.hash(
    modelVersion,
    Object.hashAllUnordered([
      for (final e in scores.entries) Object.hash(e.key, e.value),
    ]),
    Object.hashAll(observedSigns),
  );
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
