import '../evidence/evidence.dart';
import 'case_event_type.dart';

sealed class CasePayload {
  const CasePayload();

  CaseEventType get type;

  Map<String, Object?> toJson();
}

final class CaseOpened extends CasePayload {
  const CaseOpened({required this.cropId, required this.unionId});

  factory CaseOpened.fromJson(Map<String, Object?> json) => CaseOpened(
    cropId: _string(json, 'crop_id'),
    unionId: _string(json, 'union_id'),
  );

  final String cropId;
  final String unionId;

  @override
  CaseEventType get type => CaseEventType.caseOpened;

  @override
  Map<String, Object?> toJson() => {'crop_id': cropId, 'union_id': unionId};

  @override
  bool operator ==(Object other) =>
      other is CaseOpened && other.cropId == cropId && other.unionId == unionId;

  @override
  int get hashCode => Object.hash(cropId, unionId);

  @override
  String toString() => 'CaseOpened(cropId: $cropId, unionId: $unionId)';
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

String _string(Map<String, Object?> json, String key) => switch (json[key]) {
  final String value => value,
  _ => throw FormatException('payload field "$key" must be a string'),
};
