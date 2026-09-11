// No user-facing literal in fd_farmer_ui's features: every word comes from the pack
// through SpokenText(key) (plan §9). Run from mobile/: fvm dart run tool/check_raw_strings.dart
import 'dart:io';

final _patterns = [
  RegExp(r'''\bText\(\s*r?['"]'''),
  RegExp(r'''\bTextSpan\(\s*text:\s*r?['"]'''),
];

List<String> rawStringViolations(Map<String, String> sources) => [
  for (final MapEntry(key: path, value: source) in sources.entries)
    for (final (i, line) in source.split('\n').indexed)
      if (_patterns.any((p) => p.hasMatch(line)))
        '$path:${i + 1}: ${line.trim()}',
];

void main() {
  final root = Directory('packages/fd_farmer_ui/lib/features');
  final violations = rawStringViolations({
    if (root.existsSync())
      for (final file
          in root
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart')))
        file.path: file.readAsStringSync(),
  });
  if (violations.isEmpty) {
    stdout.writeln('check_raw_strings: OK');
    return;
  }
  for (final violation in violations) {
    stderr.writeln('check_raw_strings: $violation');
  }
  exitCode = 1;
}
