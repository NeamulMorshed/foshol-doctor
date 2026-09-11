import 'package:fd_domain/fd_domain.dart';

import 'diagnosis_model.dart';

// A model and the calibration shipped in the same model pack (plan §4.4).
final class InstalledModel {
  const InstalledModel({required this.model, required this.calibration});

  final DiagnosisModel model;
  final Calibration calibration;
}

// Keyed by version, so a case always uses the model it opened with (plan §3.2).
abstract interface class ModelRegistry {
  // The model version a new case opens with.
  String get activeVersion;

  // Null when that model pack is not installed on this device.
  Future<InstalledModel?> forVersion(String modelVersion);
}
