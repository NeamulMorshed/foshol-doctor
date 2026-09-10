import 'package:fd_domain/fd_domain.dart';

// Agronomy rules from content packs, keyed by version so a case always uses the
// pack it opened with (plan §3.2). UI copy is a separate, presentation-only port.
abstract interface class AgronomyRules {
  // The pack a new case opens with.
  String get activeVersion;

  // Null when that pack version is not installed on this device.
  Future<CaseRules?> forVersion(String contentVersion);
}
