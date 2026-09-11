import '../decision/inference_result.dart';
import '../evidence/evidence.dart';
import '../ids.dart';
import '../treatment/treatment.dart';
import 'case_event_type.dart';

sealed class CasePayload {
  const CasePayload();

  CaseEventType get type;

  Map<String, Object?> toJson();
}

final class CaseOpened extends CasePayload {
  const CaseOpened({required this.cropId, required this.unionId, this.fieldId});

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
  );

  final String cropId;
  final String unionId;

  // The device-local field record (decision P1b-9). Left out of the payload when null,
  // so Phase 0 and 1a events keep their hashes.
  final FieldId? fieldId;

  @override
  CaseEventType get type => CaseEventType.caseOpened;

  @override
  Map<String, Object?> toJson() => {
    'crop_id': cropId,
    'union_id': unionId,
    if (fieldId case final id?) 'field_id': id,
  };

  @override
  bool operator ==(Object other) =>
      other is CaseOpened &&
      other.cropId == cropId &&
      other.unionId == unionId &&
      other.fieldId == fieldId;

  @override
  int get hashCode => Object.hash(cropId, unionId, fieldId);

  @override
  String toString() =>
      'CaseOpened(cropId: $cropId, unionId: $unionId, fieldId: $fieldId)';
}

final class EvidenceAdded extends CasePayload {
  const EvidenceAdded({required this.evidenceType});

  factory EvidenceAdded.fromJson(Map<String, Object?> json) => EvidenceAdded(
    evidenceType: EvidenceType.fromWire(_string(json, 'evidence_type')),
  );

  final EvidenceType evidenceType;

  @override
  CaseEventType get type => CaseEventType.evidenceAdded;

  @override
  Map<String, Object?> toJson() => {'evidence_type': evidenceType.wire};

  @override
  bool operator ==(Object other) =>
      other is EvidenceAdded && other.evidenceType == evidenceType;

  @override
  int get hashCode => evidenceType.hashCode;

  @override
  String toString() => 'EvidenceAdded(evidenceType: $evidenceType)';
}

// Provisional until its payload schema is frozen in contracts/events/v1
// (amendment-01 rev 2 §3.6).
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

// Provisional until its payload schema is frozen in contracts/events/v1
// (amendment-01 rev 2 §3.6).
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
      _sameList(other.reasons, reasons);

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

bool _sameList<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
