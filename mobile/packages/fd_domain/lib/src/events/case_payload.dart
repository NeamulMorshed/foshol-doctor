import '../decision/incidence.dart';
import '../decision/inference_result.dart';
import '../evidence/evidence.dart';
import '../follow_up/calendar.dart';
import '../ids.dart';
import '../list_equality.dart';
import '../treatment/treatment.dart';
import 'case_event_type.dart';

sealed class CasePayload {
  const CasePayload();

  CaseEventType get type;

  Map<String, Object?> toJson();
}

final class CaseOpened extends CasePayload {
  const CaseOpened({
    required this.cropId,
    required this.unionId,
    this.fieldId,
    this.followsCaseId,
  });

  factory CaseOpened.fromJson(Map<String, Object?> json) => CaseOpened(
    cropId: _string(json, 'crop_id'),
    unionId: _string(json, 'union_id'),
    fieldId: switch (json['field_id']) {
      null => null,
      final String id => FieldId(id),
      _ => throw const FormatException(
        'payload field "field_id" must be a string',
      ),
    },
    followsCaseId: switch (json['follows_case_id']) {
      null => null,
      final String id => CaseId(id),
      _ => throw const FormatException(
        'payload field "follows_case_id" must be a string',
      ),
    },
  );

  final String cropId;
  final String unionId;

  // The device-local field record (decision P1b-9). Left out of the payload when null,
  // so Phase 0 and 1a events keep their hashes.
  final FieldId? fieldId;

  // The case whose follow-up answered "no change" (phase-2b decision P2b-12). Left out
  // of the payload when null.
  final CaseId? followsCaseId;

  @override
  CaseEventType get type => CaseEventType.caseOpened;

  @override
  Map<String, Object?> toJson() => {
    'crop_id': cropId,
    'union_id': unionId,
    if (fieldId case final id?) 'field_id': id,
    if (followsCaseId case final id?) 'follows_case_id': id,
  };

  @override
  bool operator ==(Object other) =>
      other is CaseOpened &&
      other.cropId == cropId &&
      other.unionId == unionId &&
      other.fieldId == fieldId &&
      other.followsCaseId == followsCaseId;

  @override
  int get hashCode => Object.hash(cropId, unionId, fieldId, followsCaseId);

  @override
  String toString() =>
      'CaseOpened(cropId: $cropId, unionId: $unionId, fieldId: $fieldId, followsCaseId: $followsCaseId)';
}

final class EvidenceAdded extends CasePayload {
  const EvidenceAdded({
    required this.evidenceType,
    this.modelScores,
    this.qualityWeight = 1.0,
  });

  factory EvidenceAdded.fromJson(Map<String, Object?> json) => EvidenceAdded(
    evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
    modelScores: switch (json['model_scores']) {
      null => null,
      final Map m => ModelScores.fromPayload(m.cast<String, Object?>()),
      _ => throw const FormatException(
        'payload field "model_scores" must be an object',
      ),
    },
    qualityWeight: switch (json['quality_weight']) {
      null => 1.0,
      final num w when w > 0 && w <= 1 => w.toDouble(),
      _ => throw const FormatException(
        'payload field "quality_weight" must be in (0, 1]',
      ),
    },
  );

  final EvidenceType evidenceType;

  // The model's raw scores for a model-eligible photo, stored so no later decision needs
  // the photo again (phase-2b decision P2b-2). Null before Phase 2b and for other photos.
  final ModelScores? modelScores;

  // Below 1 for a photo kept after a failed quality check (DiagnosePhoto.usedAnywayWeight).
  final double qualityWeight;

  ScoredEvidence? get scored => switch (modelScores) {
    final scores? => ScoredEvidence(
      evidenceType: evidenceType,
      scores: scores,
      qualityWeight: qualityWeight,
    ),
    null => null,
  };

  @override
  CaseEventType get type => CaseEventType.evidenceAdded;

  // Unset fields stay out, so Phase 0 and 1 events keep their hashes.
  @override
  Map<String, Object?> toJson() => {
    'evidence_type': evidenceType.wire,
    if (modelScores case final scores?) 'model_scores': scores.toJson(),
    if (qualityWeight != 1.0) 'quality_weight': qualityWeight,
  };

  @override
  bool operator ==(Object other) =>
      other is EvidenceAdded &&
      other.evidenceType == evidenceType &&
      other.modelScores == modelScores &&
      other.qualityWeight == qualityWeight;

  @override
  int get hashCode => Object.hash(evidenceType, modelScores, qualityWeight);

  @override
  String toString() =>
      'EvidenceAdded($evidenceType, scored: ${modelScores != null})';
}

final class EvidenceRequested extends CasePayload {
  const EvidenceRequested({required this.evidenceType});

  factory EvidenceRequested.fromJson(Map<String, Object?> json) =>
      EvidenceRequested(
        evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
      );

  final EvidenceType evidenceType;

  @override
  CaseEventType get type => CaseEventType.evidenceRequested;

  @override
  Map<String, Object?> toJson() => {'evidence_type': evidenceType.wire};

  @override
  bool operator ==(Object other) =>
      other is EvidenceRequested && other.evidenceType == evidenceType;

  @override
  int get hashCode => evidenceType.hashCode;

  @override
  String toString() => 'EvidenceRequested(evidenceType: $evidenceType)';
}

// The farmer stopped the loop at this ask ("থাক", flows §5.5).
final class EvidenceSkipped extends CasePayload {
  const EvidenceSkipped({required this.evidenceType});

  factory EvidenceSkipped.fromJson(Map<String, Object?> json) =>
      EvidenceSkipped(
        evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
      );

  final EvidenceType evidenceType;

  @override
  CaseEventType get type => CaseEventType.evidenceSkipped;

  @override
  Map<String, Object?> toJson() => {'evidence_type': evidenceType.wire};

  @override
  bool operator ==(Object other) =>
      other is EvidenceSkipped && other.evidenceType == evidenceType;

  @override
  int get hashCode => evidenceType.hashCode;

  @override
  String toString() => 'EvidenceSkipped(evidenceType: $evidenceType)';
}

// The decision after a piece of evidence, or after the describe path's answers.
final class InferenceRecorded extends CasePayload {
  const InferenceRecorded(this.result);

  factory InferenceRecorded.fromJson(Map<String, Object?> json) =>
      InferenceRecorded(InferenceResult.fromJson(json));

  final InferenceResult result;

  @override
  CaseEventType get type => CaseEventType.inferenceRecorded;

  // The frozen inference contract, unchanged (contracts/inference/v1).
  @override
  Map<String, Object?> toJson() => result.toJson();

  @override
  bool operator ==(Object other) =>
      other is InferenceRecorded && other.result == result;

  @override
  int get hashCode => result.hashCode;

  @override
  String toString() =>
      'InferenceRecorded(${result.top.problemId}, ${result.band.wire}, ${result.abstainReason?.wire})';
}

final class IncidenceRecorded extends CasePayload {
  const IncidenceRecorded(this.incidence);

  factory IncidenceRecorded.fromJson(Map<String, Object?> json) =>
      switch (json['skipped']) {
        true => const IncidenceRecorded(Incidence.skipped()),
        false => IncidenceRecorded(_incidence(json)),
        _ => throw const FormatException(
          'payload field "skipped" must be a boolean',
        ),
      };

  final Incidence incidence;

  @override
  CaseEventType get type => CaseEventType.incidenceRecorded;

  @override
  Map<String, Object?> toJson() => incidence.skipped
      ? {'skipped': true}
      : {
          'skipped': false,
          'plants_checked': incidence.checked,
          'plants_affected': incidence.affected,
        };

  @override
  bool operator ==(Object other) =>
      other is IncidenceRecorded && other.incidence == incidence;

  @override
  int get hashCode => incidence.hashCode;

  @override
  String toString() => 'IncidenceRecorded($incidence)';

  static Incidence _incidence(Map<String, Object?> json) {
    final checked = json['plants_checked'];
    final affected = json['plants_affected'];
    if (checked is! int ||
        affected is! int ||
        checked < Incidence.minPlants ||
        checked > Incidence.maxPlants ||
        affected < 0 ||
        affected > checked) {
      throw FormatException(
        'not an incidence: $checked checked, $affected affected',
      );
    }
    return Incidence(checked: checked, affected: affected);
  }
}

enum ContextKind {
  part('part'),
  symptom('symptom'),
  question('question');

  const ContextKind(this.wire);

  final String wire;

  static ContextKind fromWire(String wire) => values.firstWhere(
    (kind) => kind.wire == wire,
    orElse: () => throw FormatException('unknown context kind: $wire'),
  );
}

// One answer on the describe path (PRD §10.2). The ids come from the case's pack.
final class ContextAnswered extends CasePayload {
  const ContextAnswered.part(this.id) : kind = ContextKind.part, answer = null;

  const ContextAnswered.symptom(this.id)
    : kind = ContextKind.symptom,
      answer = null;

  const ContextAnswered.question(this.id, {required bool this.answer})
    : kind = ContextKind.question;

  factory ContextAnswered.fromJson(Map<String, Object?> json) {
    final id = _string(json, 'id');
    return switch ((
      ContextKind.fromWire(_string(json, 'kind')),
      json['answer'],
    )) {
      (ContextKind.question, final bool answer) => ContextAnswered.question(
        id,
        answer: answer,
      ),
      (ContextKind.part, null) => ContextAnswered.part(id),
      (ContextKind.symptom, null) => ContextAnswered.symptom(id),
      _ => throw const FormatException(
        'only a question has an answer, and it must be a boolean',
      ),
    };
  }

  // The symptom id when no picture matched (phase-2b decision P2b-9).
  static const noSymptom = 'none';

  final ContextKind kind;
  final String id;
  final bool? answer;

  @override
  CaseEventType get type => CaseEventType.contextAnswered;

  @override
  Map<String, Object?> toJson() => {
    'kind': kind.wire,
    'id': id,
    if (answer case final a?) 'answer': a,
  };

  @override
  bool operator ==(Object other) =>
      other is ContextAnswered &&
      other.kind == kind &&
      other.id == id &&
      other.answer == answer;

  @override
  int get hashCode => Object.hash(kind, id, answer);

  @override
  String toString() =>
      'ContextAnswered(${kind.wire} $id${answer == null ? '' : ': $answer'})';
}

// "এটা ঠিক না" about the named diagnosis the farmer was shown (plan §2.1).
final class DisputeRaised extends CasePayload {
  const DisputeRaised({required this.problemId, required this.band});

  factory DisputeRaised.fromJson(Map<String, Object?> json) => DisputeRaised(
    problemId: _string(json, 'problem_id'),
    band: ConfidenceBand.fromWire(_string(json, 'band')),
  );

  final String problemId;
  final ConfidenceBand band;

  @override
  CaseEventType get type => CaseEventType.disputeRaised;

  @override
  Map<String, Object?> toJson() => {'problem_id': problemId, 'band': band.wire};

  @override
  bool operator ==(Object other) =>
      other is DisputeRaised &&
      other.problemId == problemId &&
      other.band == band;

  @override
  int get hashCode => Object.hash(problemId, band);

  @override
  String toString() => 'DisputeRaised($problemId, ${band.wire})';
}

final class FollowUpScheduled extends CasePayload {
  const FollowUpScheduled({required this.treatmentId, required this.dueOn});

  factory FollowUpScheduled.fromJson(Map<String, Object?> json) =>
      FollowUpScheduled(
        treatmentId: _string(json, 'treatment_id'),
        dueOn: dateFromWire(_string(json, 'due_on')),
      );

  final String treatmentId;

  // An Asia/Dhaka calendar date, as a UTC midnight (phase-2b decision P2b-11).
  final DateTime dueOn;

  @override
  CaseEventType get type => CaseEventType.followUpScheduled;

  @override
  Map<String, Object?> toJson() => {
    'treatment_id': treatmentId,
    'due_on': dateWire(dueOn),
  };

  @override
  bool operator ==(Object other) =>
      other is FollowUpScheduled &&
      other.treatmentId == treatmentId &&
      other.dueOn == dueOn;

  @override
  int get hashCode => Object.hash(treatmentId, dueOn);

  @override
  String toString() => 'FollowUpScheduled($treatmentId, ${dateWire(dueOn)})';
}

enum Outcome {
  resolved('resolved'),
  improving('improving'),
  noChange('no_change'),
  worse('worse');

  const Outcome(this.wire);

  final String wire;

  static Outcome fromWire(String wire) => values.firstWhere(
    (outcome) => outcome.wire == wire,
    orElse: () => throw FormatException('unknown outcome: $wire'),
  );
}

// The follow-up's answer (PRD §10.10). Phase 2c escalates "worse" at top priority.
final class OutcomeRecorded extends CasePayload {
  const OutcomeRecorded({required this.outcome, required this.treatmentId});

  factory OutcomeRecorded.fromJson(Map<String, Object?> json) =>
      OutcomeRecorded(
        outcome: Outcome.fromWire(_string(json, 'outcome')),
        treatmentId: _string(json, 'treatment_id'),
      );

  final Outcome outcome;
  final String treatmentId;

  @override
  CaseEventType get type => CaseEventType.outcomeRecorded;

  @override
  Map<String, Object?> toJson() => {
    'outcome': outcome.wire,
    'treatment_id': treatmentId,
  };

  @override
  bool operator ==(Object other) =>
      other is OutcomeRecorded &&
      other.outcome == outcome &&
      other.treatmentId == treatmentId;

  @override
  int get hashCode => Object.hash(outcome, treatmentId);

  @override
  String toString() => 'OutcomeRecorded(${outcome.wire}, $treatmentId)';
}

final class CaseClosed extends CasePayload {
  const CaseClosed();

  @override
  CaseEventType get type => CaseEventType.caseClosed;

  @override
  Map<String, Object?> toJson() => {};

  @override
  bool operator ==(Object other) => other is CaseClosed;

  @override
  int get hashCode => (CaseClosed).hashCode;

  @override
  String toString() => 'CaseClosed()';
}

// A payload whose schema is not frozen in contracts/ yet.
final class UntypedPayload extends CasePayload {
  const UntypedPayload(this.type, this.fields);

  @override
  final CaseEventType type;
  final Map<String, Object?> fields;

  @override
  Map<String, Object?> toJson() => fields;

  @override
  String toString() => 'UntypedPayload(${type.wire}, $fields)';
}

// case_id is the profile_id: one consent stream per profile (contracts/README.md).
final class ConsentGranted extends CasePayload {
  const ConsentGranted({required this.consentTextVersion});

  factory ConsentGranted.fromJson(Map<String, Object?> json) =>
      ConsentGranted(consentTextVersion: _string(json, 'consent_text_version'));

  final String consentTextVersion;

  @override
  CaseEventType get type => CaseEventType.consentGranted;

  @override
  Map<String, Object?> toJson() => {'consent_text_version': consentTextVersion};

  @override
  bool operator ==(Object other) =>
      other is ConsentGranted && other.consentTextVersion == consentTextVersion;

  @override
  int get hashCode => consentTextVersion.hashCode;

  @override
  String toString() => 'ConsentGranted($consentTextVersion)';
}

final class ConsentWithdrawn extends CasePayload {
  const ConsentWithdrawn();

  @override
  CaseEventType get type => CaseEventType.consentWithdrawn;

  @override
  Map<String, Object?> toJson() => {};

  @override
  bool operator ==(Object other) => other is ConsentWithdrawn;

  @override
  int get hashCode => (ConsentWithdrawn).hashCode;

  @override
  String toString() => 'ConsentWithdrawn()';
}

// A photo the farmer kept after it failed the quality check (flows §5.2, "use anyway").
final class QualityCheckFailed extends CasePayload {
  QualityCheckFailed({
    required this.evidenceType,
    required List<QualityProblem> reasons,
  }) : reasons = List.unmodifiable(reasons) {
    if (reasons.isEmpty) {
      throw ArgumentError.value(reasons, 'reasons', 'must not be empty');
    }
  }

  factory QualityCheckFailed.fromJson(Map<String, Object?> json) =>
      QualityCheckFailed(
        evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
        reasons: [
          for (final r in _strings(json, 'reasons')) QualityProblem.fromWire(r),
        ],
      );

  final EvidenceType evidenceType;
  final List<QualityProblem> reasons;

  @override
  CaseEventType get type => CaseEventType.qualityCheckFailed;

  @override
  Map<String, Object?> toJson() => {
    'evidence_type': evidenceType.wire,
    'reasons': [for (final r in reasons) r.wire],
  };

  @override
  bool operator ==(Object other) =>
      other is QualityCheckFailed &&
      other.evidenceType == evidenceType &&
      listEquals(other.reasons, reasons);

  @override
  int get hashCode => Object.hash(evidenceType, Object.hashAll(reasons));

  @override
  String toString() => 'QualityCheckFailed($evidenceType, $reasons)';
}

// What the farmer was shown.
final class DiagnosisPresented extends CasePayload {
  const DiagnosisPresented({required this.problemId, required this.band});

  factory DiagnosisPresented.fromJson(Map<String, Object?> json) =>
      DiagnosisPresented(
        problemId: switch (json['problem_id']) {
          null => null,
          final String id => id,
          _ => throw const FormatException(
            'payload field "problem_id" must be a string or null',
          ),
        },
        band: ConfidenceBand.fromWire(_string(json, 'band')),
      );

  // Null when the app abstained: the farmer heard "not sure", never a ranked list
  // (PRD §10.6).
  final String? problemId;
  final ConfidenceBand band;

  @override
  CaseEventType get type => CaseEventType.diagnosisPresented;

  @override
  Map<String, Object?> toJson() => {'problem_id': problemId, 'band': band.wire};

  @override
  bool operator ==(Object other) =>
      other is DiagnosisPresented &&
      other.problemId == problemId &&
      other.band == band;

  @override
  int get hashCode => Object.hash(problemId, band);

  @override
  String toString() => 'DiagnosisPresented($problemId, ${band.wire})';
}

final class TreatmentIssued extends CasePayload {
  const TreatmentIssued(this.treatment);

  factory TreatmentIssued.fromJson(Map<String, Object?> json) =>
      TreatmentIssued(TreatmentTemplate.fromJson(json));

  final TreatmentTemplate treatment;

  @override
  CaseEventType get type => CaseEventType.treatmentIssued;

  @override
  Map<String, Object?> toJson() => treatment.toJson();

  @override
  bool operator ==(Object other) =>
      other is TreatmentIssued && other.treatment == treatment;

  @override
  int get hashCode => treatment.hashCode;

  @override
  String toString() => 'TreatmentIssued($treatment)';
}

// The farmer tapped "done" on a treatment step (PRD §6 feature 11).
final class ActionTaken extends CasePayload {
  const ActionTaken({required this.treatmentId, required this.stepKey});

  factory ActionTaken.fromJson(Map<String, Object?> json) => ActionTaken(
    treatmentId: _string(json, 'treatment_id'),
    stepKey: _string(json, 'step_key'),
  );

  final String treatmentId;
  final String stepKey;

  @override
  CaseEventType get type => CaseEventType.actionTaken;

  @override
  Map<String, Object?> toJson() => {
    'treatment_id': treatmentId,
    'step_key': stepKey,
  };

  @override
  bool operator ==(Object other) =>
      other is ActionTaken &&
      other.treatmentId == treatmentId &&
      other.stepKey == stepKey;

  @override
  int get hashCode => Object.hash(treatmentId, stepKey);

  @override
  String toString() => 'ActionTaken($treatmentId, $stepKey)';
}

String _string(Map<String, Object?> json, String key) => switch (json[key]) {
  final String value => value,
  _ => throw FormatException('payload field "$key" must be a string'),
};

List<String> _strings(Map<String, Object?> json, String key) =>
    switch (json[key]) {
      final List<Object?> list when list.every((e) => e is String) =>
        list.cast<String>(),
      _ => throw FormatException(
        'payload field "$key" must be a list of strings',
      ),
    };
