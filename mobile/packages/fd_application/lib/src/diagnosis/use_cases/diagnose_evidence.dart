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

// Scores one photo with the case's pinned model, decides with DecisionPolicy, and
// appends evidence_added + inference_recorded (amendment-01 rev 2 §3.3).
//
// It decides on this photo alone. Combining it with the case's earlier photos needs
// their raw scores stored, which arrives with the Phase 2 evidence loop.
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

    final List<CasePayload> added;
    switch (CaseDecider.decide(
      AddEvidence(evidenceType: evidenceType),
      pinned.state,
      caseRules,
    )) {
      case CaseRejected(:final reason):
        return DiagnoseRejected(reason);
      case CaseAccepted(:final events):
        added = events;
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
        await store.append([for (final p in added) draft(p)]),
      );
    }

    final scores = await installed.model.score(
      ModelInput(
        imagePath: imagePath,
        cropId: pinned.opening!.cropId,
        evidenceType: evidenceType,
      ),
    );
    final result =
        DecisionPolicy(
          calibration: installed.calibration,
          modelEligible: caseRules.modelEligible,
          contentVersion: pinned.contentVersion,
        ).decide([
          ScoredEvidence(
            evidenceType: evidenceType,
            scores: scores,
            qualityWeight: qualityWeight,
          ),
        ]);
    // The payload is the frozen inference contract (contracts/inference/v1).
    final events = await store.append([
      for (final p in added) draft(p),
      draft(UntypedPayload(CaseEventType.inferenceRecorded, result.toJson())),
    ]);
    return Diagnosed(events, result);
  }
}
