import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

void main() {
  final installed = InstalledModel(
    model: PlaceholderModel(
      modelVersion: 'placeholder-0.1.0',
      script: const [
        ModelScores(modelVersion: 'placeholder-0.1.0', scores: {'healthy': 1}),
      ],
    ),
    calibration: const Calibration(
      temperature: 1,
      defaultFloor: 0.5,
      verySureAt: 0.85,
      fairlySureAt: 0.65,
    ),
  );

  test('serves its one model, and only for that version', () async {
    final registry = StaticModelRegistry(installed);

    expect(registry.activeVersion, 'placeholder-0.1.0');
    expect(await registry.forVersion('placeholder-0.1.0'), same(installed));
    expect(await registry.forVersion('rice-v1.0.0'), isNull);
  });
}
