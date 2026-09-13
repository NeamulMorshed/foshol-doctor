import 'package:fd_domain/fd_domain.dart';

import '../../cases/pinned_case.dart';
import '../../cases/ports/case_event_store.dart';
import '../../content/ports/agronomy_rules.dart';
import '../../shared/device_context.dart';
import '../../shared/ports/clock.dart';
import '../../shared/ports/id_generator.dart';
import '../ports/diagnosis_model.dart';
import '../ports/model_registry.dart';

sealed class DiagnoseOutcome {
  const DiagnoseOutcome();
}

final class Diagnosed extends DiagnoseOutcome {
  const Diagnosed(this.events, this.result);

  final List<CaseEvent> events;
  final InferenceResult result;
}

// Kept as evidence but not scored: the pack doesn't mark this evidence type
// model-eligible.
final class EvidenceRecorded extends DiagnoseOutcome {
  const EvidenceRecorded(this.events);

  final List<CaseEvent> events;
}

final class DiagnoseRejected extends DiagnoseOutcome {
  const DiagnoseRejected(this.reason);

  final CaseRejection reason;
}

final class DiagnosisNeedsContentPack extends DiagnoseOutcome {
  const DiagnosisNeedsContentPack(this.contentVersion);

  final String contentVersion;
}

final class DiagnosisNeedsModelPack extends DiagnoseOutcome {
  const DiagnosisNeedsModelPack(this.modelVersion);

  final String modelVersion;
}

// Scores one photo with the case's pinned model, stores its raw scores, decides on every
// photo in the case with DecisionPolicy, and appends evidence_added + inference_recorded
// (amendment-01 rev 2 §3.3; phase-2b P2b-2).
final class DiagnoseEvidence {
  const DiagnoseEvidence({
    required this.store,
    required this.rules,
    required this.models,
    required this.clock,
    required this.ids,
    required this.device,
    this.codec = const EventCodec(),
  });

  final CaseEventStore store;
  final AgronomyRules rules;
  final ModelRegistry models;
  final Clock clock;
  final IdGenerator ids;
  final DeviceContext device;
  final EventCodec codec;

  Future<DiagnoseOutcome> call({
    required CaseId caseId,
    required ProfileId profileId,
    required String imagePath,
    required EvidenceType evidenceType,
    double qualityWeight = 1.0,
  }) async {
    final pinned = await PinnedCase.load(
      store: store,
      codec: codec,
      caseId: caseId,
      activeContentVersion: rules.activeVersion,
      activeModelVersion: models.activeVersion,
    );
    final caseRules = await rules.forVersion(pinned.contentVersion);
    if (caseRules == null) {
      return DiagnosisNeedsContentPack(pinned.contentVersion);
    }
    final installed = await models.forVersion(pinned.modelVersion);
    if (installed == null) return DiagnosisNeedsModelPack(pinned.modelVersion);

    // The decider says whether this case takes evidence before anything is scored.
    if (CaseDecider.decide(
          AddEvidence(evidenceType: evidenceType),
          pinned.state,
          caseRules,
        )
        case CaseRejected(:final reason)) {
      return DiagnoseRejected(reason);
    }

    EventDraft draft(CasePayload payload) => pinned.draft(
      eventId: ids.newEventId(),
      caseId: caseId,
      profileId: profileId,
      device: device,
      deviceTime: clock.now(),
      payload: payload,
      mediaPath: payload is EvidenceAdded ? imagePath : null,
    );

    if (!caseRules.modelEligible.contains(evidenceType)) {
      return EvidenceRecorded(
        await store.append([draft(EvidenceAdded(evidenceType: evidenceType))]),
      );
    }

    final scores = await installed.model.score(
      ModelInput(
        imagePath: imagePath,
        cropId: pinned.opening!.cropId,
        evidenceType: evidenceType,
      ),
    );
    // Checked above before scoring; should the decider still refuse, say why it did.
    final List<CasePayload> accepted;
    switch (CaseDecider.decide(
      AddEvidence(
        evidenceType: evidenceType,
        modelScores: scores,
        qualityWeight: qualityWeight,
      ),
      pinned.state,
      caseRules,
    )) {
      case CaseAccepted(:final events):
        accepted = events;
      case CaseRejected(:final reason):
        return DiagnoseRejected(reason);
    }
    // Every earlier photo counts from its stored scores, never by scoring it again (F3);
    // a photo that isn't a rice leaf stays out of the combination (P2b-19).
    final result =
        DecisionPolicy(
          calibration: installed.calibration,
          modelEligible: caseRules.modelEligible,
          contentVersion: pinned.contentVersion,
        ).decideCase([
          ...pinned.state.scored,
          ScoredEvidence(
            evidenceType: evidenceType,
            scores: scores,
            qualityWeight: qualityWeight,
          ),
        ]);
    final events = await store.append([
      for (final p in accepted) draft(p),
      draft(InferenceRecorded(result)),
    ]);
    return Diagnosed(events, result);
  }
}
