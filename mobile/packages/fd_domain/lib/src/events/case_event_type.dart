enum CaseEventType {
  caseOpened('case_opened'),
  contextAnswered('context_answered'),
  evidenceAdded('evidence_added'),
  qualityCheckFailed('quality_check_failed'),
  inferenceRecorded('inference_recorded'),
  evidenceRequested('evidence_requested'),
  evidenceSkipped('evidence_skipped'),
  incidenceRecorded('incidence_recorded'),
  diagnosisPresented('diagnosis_presented'),
  treatmentIssued('treatment_issued'),
  actionTaken('action_taken'),
  escalationRaised('escalation_raised'),
  visitRequested('visit_requested'),
  voiceNoteAttached('voice_note_attached'),
  disputeRaised('dispute_raised'),
  followUpScheduled('follow_up_scheduled'),
  outcomeRecorded('outcome_recorded'),
  caseShared('case_shared'),
  caseClosed('case_closed'),
  consentGranted('consent_granted'),
  consentWithdrawn('consent_withdrawn'),
  escalationResponded('escalation_responded', deviceAuthored: false),
  diagnosisOverridden('diagnosis_overridden', deviceAuthored: false),
  chemicalStepConfirmed('chemical_step_confirmed', deviceAuthored: false),
  visitScheduled('visit_scheduled', deviceAuthored: false),
  escalationReassigned('escalation_reassigned', deviceAuthored: false),
  followUpRescheduled('follow_up_rescheduled', deviceAuthored: false);

  const CaseEventType(this.wire, {this.deviceAuthored = true});

  final String wire;
  final bool deviceAuthored;

  static CaseEventType fromWire(String wire) => values.firstWhere(
    (type) => type.wire == wire,
    orElse: () => throw FormatException('unknown event type: $wire'),
  );
}
