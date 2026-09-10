import 'canonical_json.dart';

const deviceEventTypes = <String>{
  'case_opened',
  'context_answered',
  'evidence_added',
  'quality_check_failed',
  'inference_recorded',
  'evidence_requested',
  'evidence_skipped',
  'incidence_recorded',
  'diagnosis_presented',
  'treatment_issued',
  'action_taken',
  'escalation_raised',
  'visit_requested',
  'voice_note_attached',
  'dispute_raised',
  'follow_up_scheduled',
  'outcome_recorded',
  'case_shared',
  'case_closed',
  'consent_granted',
  'consent_withdrawn',
};

final class CaseEvent {
  CaseEvent({
    required this.eventId,
    required this.caseId,
    required this.profileId,
    required this.organizationId,
    required this.deviceId,
    required this.deviceSeq,
    required this.type,
    required this.deviceTime,
    required this.contentVersion,
    required this.payload,
    required this.payloadSha256,
    this.modelVersion,
    this.schemaVersion = 1,
  }) {
    if (!deviceEventTypes.contains(type)) {
      throw ArgumentError.value(
        type,
        'type',
        'not a device-authored event type',
      );
    }
    if (deviceSeq < 1) {
      throw ArgumentError.value(deviceSeq, 'deviceSeq', 'must be >= 1');
    }
  }

  factory CaseEvent.create({
    required String eventId,
    required String caseId,
    required String profileId,
    required String organizationId,
    required String deviceId,
    required int deviceSeq,
    required String type,
    required DateTime deviceTime,
    required String contentVersion,
    required Map<String, Object?> payload,
    String? modelVersion,
  }) => CaseEvent(
    eventId: eventId,
    caseId: caseId,
    profileId: profileId,
    organizationId: organizationId,
    deviceId: deviceId,
    deviceSeq: deviceSeq,
    type: type,
    deviceTime: deviceTime,
    contentVersion: contentVersion,
    modelVersion: modelVersion,
    payload: payload,
    payloadSha256: canonicalSha256(payload),
  );

  factory CaseEvent.fromJson(Map<String, Object?> json) => CaseEvent(
    eventId: json['event_id']! as String,
    caseId: json['case_id']! as String,
    profileId: json['profile_id']! as String,
    organizationId: json['organization_id']! as String,
    deviceId: json['device_id']! as String,
    deviceSeq: json['device_seq']! as int,
    type: json['type']! as String,
    schemaVersion: json['schema_version']! as int,
    deviceTime: DateTime.parse(json['device_time']! as String),
    contentVersion: json['content_version']! as String,
    modelVersion: json['model_version'] as String?,
    payload: Map<String, Object?>.from(json['payload']! as Map),
    payloadSha256: json['payload_sha256']! as String,
  );

  final String eventId;
  final String caseId;
  final String profileId;
  final String organizationId;
  final String deviceId;
  final int deviceSeq;
  final String type;
  final int schemaVersion;
  final DateTime deviceTime;
  final String contentVersion;
  final String? modelVersion;
  final Map<String, Object?> payload;
  final String payloadSha256;

  Map<String, Object?> toEnvelopeJson() => {
    'event_id': eventId,
    'case_id': caseId,
    'profile_id': profileId,
    'organization_id': organizationId,
    'device_id': deviceId,
    'device_seq': deviceSeq,
    'type': type,
    'schema_version': schemaVersion,
    'device_time': DateTime.fromMillisecondsSinceEpoch(
      deviceTime.millisecondsSinceEpoch,
      isUtc: true,
    ).toIso8601String(),
    'content_version': contentVersion,
    if (modelVersion != null) 'model_version': modelVersion,
    'payload': payload,
    'payload_sha256': payloadSha256,
  };
}
