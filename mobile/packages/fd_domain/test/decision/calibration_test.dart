import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

Map<String, Object?> calibrationJson({
  num temperature = 1.5,
  num verySure = 0.85,
  num fairlySure = 0.65,
}) => {
  'temperature': temperature,
  'default_floor': 0.5,
  'class_floors': {'tungro': 0.7},
  'bands': {'very_sure': verySure, 'fairly_sure': fairlySure},
};

void main() {
  test('reads the model-pack calibration shape', () {
    final calibration = Calibration.fromJson(calibrationJson());
    expect(calibration.temperature, 1.5);
    expect(calibration.floorFor('tungro'), 0.7);
    expect(calibration.floorFor('brown_spot'), 0.5);
    expect(calibration.outOfScopeId, 'not_rice_leaf');
  });

  test('rejects a non-positive temperature', () {
    expect(
      () => Calibration.fromJson(calibrationJson(temperature: 0)),
      throwsArgumentError,
    );
  });

  test('rejects bands where fairly_sure exceeds very_sure', () {
    expect(
      () =>
          Calibration.fromJson(calibrationJson(verySure: 0.6, fairlySure: 0.7)),
      throwsArgumentError,
    );
  });
}
