import 'package:fd_domain/fd_domain.dart';

final class ModelInput {
  const ModelInput({
    required this.imagePath,
    required this.cropId,
    required this.evidenceType,
    this.growthStageId,
  });

  final String imagePath;
  final String cropId;
  final String? growthStageId;
  final EvidenceType evidenceType;
}

// Raw, uncalibrated scores only; DecisionPolicy decides (plan §4.1).
abstract interface class DiagnosisModel {
  String get modelVersion;

  Future<ModelScores> score(ModelInput input);
}
