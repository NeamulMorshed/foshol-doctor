import 'package:fd_domain/fd_domain.dart';

import '../../cases/use_cases/handle_case_command.dart';
import '../../profiles/ports/profile_store.dart';
import '../../shared/ports/id_generator.dart';
import 'diagnose_evidence.dart';

enum PhotoFailure {
  noProfile,
  contentPackMissing,
  modelPackMissing,
  notModelEligible,
  rejected,
}

sealed class PhotoOutcome {
  const PhotoOutcome();
}

final class PhotoDiagnosed extends PhotoOutcome {
  const PhotoDiagnosed({
    required this.caseId,
    required this.result,
    required this.lessCertain,
  });

  final CaseId caseId;
  final InferenceResult result;

  // The farmer kept a photo that failed the quality check (flows §5.2): the result
  // screen says so.
  final bool lessCertain;
}

final class PhotoFailed extends PhotoOutcome {
  const PhotoFailed(this.reason);

  final PhotoFailure reason;
}

// One photo, from the camera to an answer (flows §5.2–5.4).
final class DiagnosePhoto {
  const DiagnosePhoto({
    required this.profiles,
    required this.ids,
    required this.cases,
    required this.diagnose,
  });

  // A kept low-quality photo counts for half in DecisionPolicy's weighted mean. With one
  // photo per case (Phase 1) the answer is the same; the weight matters once the Phase 2
  // evidence loop combines photos.
  static const usedAnywayWeight = 0.5;

  final ProfileStore profiles;
  final IdGenerator ids;
  final HandleCaseCommand cases;
  final DiagnoseEvidence diagnose;

  Future<PhotoOutcome> call({
    required String imagePath,
    List<QualityProblem> qualityProblems = const [],
    EvidenceType evidenceType = EvidenceType.leafCloseup,
    CaseId? caseId,
  }) async {
    final profile = await profiles.activeProfile();
    if (profile == null) return const PhotoFailed(PhotoFailure.noProfile);

    final id = caseId ?? ids.newCaseId();
    if (caseId == null) {
      final field = await _field(profile);
      final opened = await cases(
        caseId: id,
        profileId: profile.id,
        command: OpenCase(
          cropId: profile.cropId,
          unionId: profile.unionId,
          fieldId: field.id,
        ),
      );
      switch (opened) {
        case CaseUpdated():
          break;
        case ContentPackMissing():
          return const PhotoFailed(PhotoFailure.contentPackMissing);
        case CaseCommandRejected():
          return const PhotoFailed(PhotoFailure.rejected);
      }
    }

    if (qualityProblems.isNotEmpty) {
      final recorded = await cases(
        caseId: id,
        profileId: profile.id,
        command: RecordQualityFailure(
          evidenceType: evidenceType,
          reasons: qualityProblems,
        ),
      );
      if (recorded is! CaseUpdated) {
        return const PhotoFailed(PhotoFailure.rejected);
      }
    }

    return switch (await diagnose(
      caseId: id,
      profileId: profile.id,
      imagePath: imagePath,
      evidenceType: evidenceType,
      qualityWeight: qualityProblems.isEmpty ? 1.0 : usedAnywayWeight,
    )) {
      Diagnosed(:final result) => PhotoDiagnosed(
        caseId: id,
        result: result,
        lessCertain: qualityProblems.isNotEmpty,
      ),
      EvidenceRecorded() => const PhotoFailed(PhotoFailure.notModelEligible),
      DiagnoseRejected() => const PhotoFailed(PhotoFailure.rejected),
      DiagnosisNeedsContentPack() => const PhotoFailed(
        PhotoFailure.contentPackMissing,
      ),
      DiagnosisNeedsModelPack() => const PhotoFailed(
        PhotoFailure.modelPackMissing,
      ),
    };
  }

  // The first diagnosis makes the profile's field, silently (flows §12).
  Future<FieldRecord> _field(FarmerProfile profile) async {
    final existing = await profiles.firstField(profile.id);
    if (existing != null) return existing;
    final field = FieldRecord(
      id: ids.newFieldId(),
      profileId: profile.id,
      cropId: profile.cropId,
      unionId: profile.unionId,
    );
    await profiles.saveField(field);
    return field;
  }
}
