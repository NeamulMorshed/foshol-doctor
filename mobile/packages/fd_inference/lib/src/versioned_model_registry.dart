import 'package:fd_application/fd_application.dart';

// A registry of installed model packs, keyed by version, so a case always
// uses the model version it opened with (plan §3.2). The scripted
// placeholder and real model packs (e.g. rice-v0.1.0) are both installed
// here; Task 4 wires this into farmer_app's bootstrap.
final class VersionedModelRegistry implements ModelRegistry {
  VersionedModelRegistry({
    required String active,
    required Map<String, InstalledModel> installed,
  }) : activeVersion = active,
       _installed = Map.unmodifiable(installed) {
    if (!_installed.containsKey(active)) {
      throw ArgumentError.value(
        active,
        'active',
        'no installed model has this version',
      );
    }
  }

  @override
  final String activeVersion;

  final Map<String, InstalledModel> _installed;

  @override
  Future<InstalledModel?> forVersion(String modelVersion) async =>
      _installed[modelVersion];
}
