// Checks the mobile layer rules that pubspec alone can't (amendment-01 rev 2 §6).
// Run from mobile/: fvm dart run tool/check_layers.dart
import 'dart:io';

import 'package:yaml/yaml.dart';

const domainAllowlist = {'crypto', 'meta', 'collection'};
const adapters = {
  'fd_data',
  'fd_content',
  'fd_inference',
  'fd_inference_litert',
  'fd_platform',
};
const presentation = {'fd_farmer_ui', 'fd_ui_kit'};
const apps = {'farmer_app'};
// Contract suites depend on package:test; nothing may ship them (amendment-01 rev 2 §5).
const testOnly = {'fd_port_contracts'};
const forbiddenInPure = [
  'dart:io',
  'dart:isolate',
  'dart:ui',
  'package:flutter/',
];

final class PackageSpec {
  const PackageSpec({
    required this.name,
    this.dependencies = const {},
    this.devDependencies = const {},
    this.libImports = const {},
  });

  final String name;
  final Set<String> dependencies;
  final Set<String> devDependencies;

  // lib/ file (relative to the package) -> the URIs it imports or exports.
  final Map<String, Set<String>> libImports;
}

List<String> checkLayers(Iterable<PackageSpec> packages) {
  final violations = <String>[];
  for (final p in packages) {
    final allowlist = switch (p.name) {
      'fd_domain' => domainAllowlist,
      'fd_application' => {...domainAllowlist, 'fd_domain'},
      _ => null,
    };
    if (allowlist != null) {
      for (final dep in p.dependencies.difference(allowlist)) {
        violations.add('${p.name} depends on $dep, outside its allowlist');
      }
      for (final MapEntry(key: file, value: uris) in p.libImports.entries) {
        for (final uri in uris.where(_forbiddenInPure)) {
          violations.add('${p.name}: $file imports $uri');
        }
      }
    }
    if (presentation.contains(p.name) || adapters.contains(p.name)) {
      for (final dep in p.dependencies.intersection(adapters)) {
        if (dep != p.name) violations.add('${p.name} depends on adapter $dep');
      }
    }
    if (p.name == 'fd_ui_kit' && p.dependencies.contains('fd_application')) {
      violations.add('fd_ui_kit depends on fd_application');
    }
    for (final dep in p.dependencies.intersection(testOnly)) {
      violations.add('${p.name} depends on test-only $dep');
    }
    for (final dep in p.dependencies.intersection(apps)) {
      violations.add('${p.name} depends on app $dep');
    }
  }
  return violations;
}

bool _forbiddenInPure(String uri) =>
    forbiddenInPure.any(uri.startsWith) ||
    adapters.any((adapter) => uri.startsWith('package:$adapter/'));

Iterable<PackageSpec> loadWorkspace(Directory root) sync* {
  final workspace =
      loadYaml(File('${root.path}/pubspec.yaml').readAsStringSync()) as YamlMap;
  for (final member in (workspace['workspace'] as YamlList).cast<String>()) {
    final dir = Directory('${root.path}/$member');
    final pubspec =
        loadYaml(File('${dir.path}/pubspec.yaml').readAsStringSync())
            as YamlMap;
    final lib = Directory('${dir.path}/lib');
    yield PackageSpec(
      name: pubspec['name'] as String,
      dependencies: _keys(pubspec['dependencies']),
      devDependencies: _keys(pubspec['dev_dependencies']),
      libImports: {
        if (lib.existsSync())
          for (final file
              in lib
                  .listSync(recursive: true)
                  .whereType<File>()
                  .where((f) => f.path.endsWith('.dart')))
            file.path.substring(dir.path.length + 1): _directiveUris(
              file.readAsStringSync(),
            ),
      },
    );
  }
}

Set<String> _keys(Object? section) =>
    section is YamlMap ? section.keys.cast<String>().toSet() : const {};

final _directive = RegExp(
  r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

Set<String> _directiveUris(String source) => {
  for (final match in _directive.allMatches(source)) match.group(1)!,
};

void main() {
  final violations = checkLayers(loadWorkspace(Directory.current));
  if (violations.isEmpty) {
    stdout.writeln('check_layers: OK');
    return;
  }
  for (final violation in violations) {
    stderr.writeln('check_layers: $violation');
  }
  exitCode = 1;
}
