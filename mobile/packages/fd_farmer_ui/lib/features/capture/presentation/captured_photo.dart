import 'package:fd_domain/fd_domain.dart';

// Why the camera is open: the extra photo the engine asked for, another photo in the
// same case (after "not a rice leaf"), or a new check after a "no change" follow-up.
// Null for a plain new check.
final class CaptureRequest {
  const CaptureRequest({this.caseId, this.ask, this.followsCaseId});

  final CaseId? caseId;
  final EvidenceAsk? ask;
  final CaseId? followsCaseId;

  EvidenceType get evidenceType =>
      ask?.evidenceType ?? EvidenceType.leafCloseup;
}

// A kept photo, and what the quality check found wrong with it (empty when nothing).
final class CapturedPhoto {
  const CapturedPhoto({
    required this.path,
    required this.problems,
    this.request,
  });

  final String path;
  final List<QualityProblem> problems;
  final CaptureRequest? request;
}
