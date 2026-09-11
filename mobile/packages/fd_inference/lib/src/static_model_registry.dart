import 'package:fd_application/fd_application.dart';

// One installed model pack (phase-1b decision P1b-13). The registry of real model packs,
// with shadow mode and rollback, arrives with model v1 (plan §7, Phase 4).
final class StaticModelRegistry implements ModelRegistry {
  StaticModelRegistry(this._installed);

  final InstalledModel _installed;

  @override
  String get activeVersion => _installed.model.modelVersion;

  @override
  Future<InstalledModel?> forVersion(String modelVersion) async =>
      modelVersion == activeVersion ? _installed : null;
}
