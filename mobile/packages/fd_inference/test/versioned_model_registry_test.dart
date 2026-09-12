import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

InstalledModel _installedModel(String version) => InstalledModel(
  model: PlaceholderModel(
    modelVersion: version,
    script: [
      ModelScores(modelVersion: version, scores: {'healthy': 1}),
    ],
  ),
  calibration: const Calibration(
    temperature: 1,
    defaultFloor: 0.5,
    verySureAt: 0.85,
    fairlySureAt: 0.65,
  ),
);

void main() {
  test(
    'forVersion finds every installed version; unknown gives null',
    () async {
      final placeholder = _installedModel('placeholder-0.1.0');
      final rice = _installedModel('rice-v0.1.0');
      final registry = VersionedModelRegistry(
        active: 'rice-v0.1.0',
        installed: {'placeholder-0.1.0': placeholder, 'rice-v0.1.0': rice},
      );

      expect(await registry.forVersion('placeholder-0.1.0'), same(placeholder));
      expect(await registry.forVersion('rice-v0.1.0'), same(rice));
      expect(await registry.forVersion('rice-v9.9.9'), isNull);
    },
  );

  test('activeVersion is the version given at construction', () {
    final registry = VersionedModelRegistry(
      active: 'placeholder-0.1.0',
      installed: {'placeholder-0.1.0': _installedModel('placeholder-0.1.0')},
    );

    expect(registry.activeVersion, 'placeholder-0.1.0');
  });

  test('an active version that is not installed throws ArgumentError', () {
    expect(
      () => VersionedModelRegistry(
        active: 'rice-v0.1.0',
        installed: {'placeholder-0.1.0': _installedModel('placeholder-0.1.0')},
      ),
      throwsArgumentError,
    );
  });
}
