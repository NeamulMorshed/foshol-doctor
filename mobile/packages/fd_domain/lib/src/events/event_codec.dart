import 'case_event.dart';
import 'case_event_type.dart';
import 'case_payload.dart';

typedef Upcaster = Map<String, Object?> Function(Map<String, Object?> payload);

final class EventCodec {
  const EventCodec({this.currentSchemaVersion = 1, this.upcasters = const {}});

  final int currentSchemaVersion;

  // Keyed by (type, from version); each returns the payload one version up.
  final Map<(CaseEventType, int), Upcaster> upcasters;

  CasePayload decode(CaseEvent event) {
    if (event.schemaVersion > currentSchemaVersion) {
      throw FormatException(
        '${event.type.wire} schema_version ${event.schemaVersion} is newer '
        'than this app understands ($currentSchemaVersion)',
      );
    }
    // Upcasters work on a copy: the stored envelope and its hash never change.
    var payload = Map<String, Object?>.of(event.payload);
    for (var v = event.schemaVersion; v < currentSchemaVersion; v++) {
      final upcast = upcasters[(event.type, v)];
      if (upcast == null) {
        throw StateError('no upcaster for ${event.type.wire} from v$v');
      }
      payload = upcast(payload);
    }
    return switch (event.type) {
      CaseEventType.caseOpened => CaseOpened.fromJson(payload),
      CaseEventType.evidenceAdded => EvidenceAdded.fromJson(payload),
      CaseEventType.evidenceRequested => EvidenceRequested.fromJson(payload),
      CaseEventType.qualityCheckFailed => QualityCheckFailed.fromJson(payload),
      CaseEventType.diagnosisPresented => DiagnosisPresented.fromJson(payload),
      CaseEventType.treatmentIssued => TreatmentIssued.fromJson(payload),
      CaseEventType.actionTaken => ActionTaken.fromJson(payload),
      CaseEventType.evidenceSkipped => EvidenceSkipped.fromJson(payload),
      CaseEventType.inferenceRecorded => InferenceRecorded.fromJson(payload),
      CaseEventType.incidenceRecorded => IncidenceRecorded.fromJson(payload),
      CaseEventType.contextAnswered => ContextAnswered.fromJson(payload),
      CaseEventType.disputeRaised => DisputeRaised.fromJson(payload),
      CaseEventType.followUpScheduled => FollowUpScheduled.fromJson(payload),
      CaseEventType.outcomeRecorded => OutcomeRecorded.fromJson(payload),
      CaseEventType.caseClosed => const CaseClosed(),
      CaseEventType.consentGranted => ConsentGranted.fromJson(payload),
      CaseEventType.consentWithdrawn => const ConsentWithdrawn(),
      final type => UntypedPayload(type, payload),
    };
  }
}
