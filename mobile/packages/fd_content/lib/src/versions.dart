// compareVersions lives in fd_domain now — fd_application needs it too for the
// min_app_version check, and there is only one copy (Task 14 review fix). Re-exported
// here so fd_content's own public API is unchanged.
export 'package:fd_domain/fd_domain.dart' show compareVersions;
