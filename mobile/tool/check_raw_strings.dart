// No user-facing literal in fd_farmer_ui's features: every word comes from the pack
// through SpokenText(key) (plan §9). Run from mobile/: fvm dart run tool/check_raw_strings.dart
import 'dart:io';

final _patterns = [
  RegExp(r'''\bText\(\s*r?['"]'''),
  RegExp(r'''\bTextSpan\(\s*text:\s*r?['"]'''),
];

// Scans the whole source, not line by line: \s already spans newlines, so this
// also catches a literal the formatter wrapped onto the call's next line.
List<String> rawStringViolations(Map<String, String> sources) {
  final violations = <String>[];
  for (final MapEntry(key: path, value: source) in sources.entries) {
    final matches = [
      for (final pattern in _patterns) ...pattern.allMatches(source),
    ]..sort((a, b) => a.start.compareTo(b.start));
    for (final match in matches) {
      violations.add(
        '$path:${_lineNumber(source, match.start)}: ${_lineAt(source, match.start)}',
      );
    }
  }
  return violations;
}

// 1-based line number containing [offset].
int _lineNumber(String source, int offset) =>
    '\n'.allMatches(source.substring(0, offset)).length + 1;

// The trimmed source line where the match at [offset] starts.
String _lineAt(String source, int offset) {
  final start = source.lastIndexOf('\n', offset) + 1;
  final end = source.indexOf('\n', offset);
  return source.substring(start, end == -1 ? source.length : end).trim();
}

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
