enum StepKind {
  free('free'),
  purchase('purchase');

  const StepKind(this.wire);

  final String wire;

  static StepKind fromWire(String wire) => values.firstWhere(
    (kind) => kind.wire == wire,
    orElse: () => throw FormatException('unknown step kind: $wire'),
  );
}

final class TreatmentStep {
  const TreatmentStep({
    required this.key,
    required this.kind,
    this.requiresWorkerConfirmation = false,
  });

  factory TreatmentStep.fromJson(Map<String, Object?> json) => TreatmentStep(
    key: json['key']! as String,
    kind: StepKind.fromWire(json['kind']! as String),
    requiresWorkerConfirmation:
        (json['requires_worker_confirmation'] as bool?) ?? false,
  );

  // The copy key; its text and audio come from the pack.
  final String key;
  final StepKind kind;

  // A gated chemical step: the farmer talks to their field worker first (PRD §10.8).
  final bool requiresWorkerConfirmation;

  Map<String, Object?> toJson() => {
    'key': key,
    'kind': kind.wire,
    'requires_worker_confirmation': requiresWorkerConfirmation,
  };

  @override
  bool operator ==(Object other) =>
      other is TreatmentStep &&
      other.key == key &&
      other.kind == kind &&
      other.requiresWorkerConfirmation == requiresWorkerConfirmation;

  @override
  int get hashCode => Object.hash(key, kind, requiresWorkerConfirmation);

  @override
  String toString() => 'TreatmentStep($key, ${kind.wire})';
}

// A pack treatment, resolved for one problem. treatment_issued stores it whole, so a
// later pack never rewrites advice already given (plan §3.2).
final class TreatmentTemplate {
  TreatmentTemplate({
    required this.treatmentId,
    required this.problemId,
    required List<TreatmentStep> steps,
    required List<String> doNotKeys,
    List<String> safetyKeys = const [],
    this.actWithinKey,
    required this.followUpDays,
  }) : steps = List.unmodifiable(steps),
       doNotKeys = List.unmodifiable(doNotKeys),
       safetyKeys = List.unmodifiable(safetyKeys);

  // The treatment_issued payload (contracts/events/v1/payloads/treatment_issued.schema.json).
  factory TreatmentTemplate.fromJson(Map<String, Object?> json) =>
      TreatmentTemplate(
        treatmentId: json['treatment_id']! as String,
        problemId: json['problem_id']! as String,
        steps: [
          for (final step in json['steps']! as List)
            TreatmentStep.fromJson((step as Map).cast<String, Object?>()),
        ],
        doNotKeys: (json['do_not_keys']! as List).cast<String>(),
        safetyKeys: ((json['safety_keys'] as List?) ?? const []).cast<String>(),
        actWithinKey: json['act_within_key'] as String?,
        followUpDays: json['follow_up_days']! as int,
      );

  final String treatmentId;
  final String problemId;

  // In order; free steps first (the pack validator enforces it).
  final List<TreatmentStep> steps;
  final List<String> doNotKeys;
  final List<String> safetyKeys;
  final String? actWithinKey;
  final int followUpDays;

  bool get needsPurchase => steps.any((s) => s.kind == StepKind.purchase);

  TreatmentStep? step(String key) {
    for (final s in steps) {
      if (s.key == key) return s;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'problem_id': problemId,
    'treatment_id': treatmentId,
    'steps': [for (final s in steps) s.toJson()],
    'do_not_keys': doNotKeys,
    'safety_keys': safetyKeys,
    if (actWithinKey case final key?) 'act_within_key': key,
    'follow_up_days': followUpDays,
  };

  @override
  bool operator ==(Object other) =>
      other is TreatmentTemplate &&
      other.treatmentId == treatmentId &&
      other.problemId == problemId &&
      _same(other.steps, steps) &&
      _same(other.doNotKeys, doNotKeys) &&
      _same(other.safetyKeys, safetyKeys) &&
      other.actWithinKey == actWithinKey &&
      other.followUpDays == followUpDays;

  @override
  int get hashCode => Object.hash(
    treatmentId,
    problemId,
    Object.hashAll(steps),
    Object.hashAll(doNotKeys),
    Object.hashAll(safetyKeys),
    actWithinKey,
    followUpDays,
  );

  @override
  String toString() => 'TreatmentTemplate($treatmentId for $problemId)';
}

bool _same<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
