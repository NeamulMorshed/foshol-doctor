// Orders "major.minor.patch" versions of packs and of the app (plan §4.4). Shared by
// fd_content (the pack shelf) and fd_application (min_app_version checks), so there is
// exactly one comparison (Task 14 review fix).
int compareVersions(String a, String b) {
  final left = _parts(a);
  final right = _parts(b);
  for (var i = 0; i < 3; i++) {
    final c = left[i].compareTo(right[i]);
    if (c != 0) return c;
  }
  return 0;
}

List<int> _parts(String version) {
  final parts = version.split('.');
  if (parts.length != 3) {
    throw FormatException('not a major.minor.patch version: $version');
  }
  return [for (final p in parts) int.parse(p)];
}
