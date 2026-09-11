import 'dart:io';

import 'package:test/test.dart';

import '../tool/check_layers.dart';

PackageSpec pkg(
  String name, {
  Set<String> deps = const {},
  Set<String> devDeps = const {},
  Map<String, Set<String>> imports = const {},
}) => PackageSpec(
  name: name,
  dependencies: deps,
  devDependencies: devDeps,
  libImports: imports,
);

// The layering amendment-01 rev 2 §3.1 intends.
final intended = [
  pkg('fd_domain', deps: {'crypto'}, devDeps: {'lints', 'test'}),
  pkg('fd_application', deps: {'fd_domain'}, devDeps: {'lints', 'test'}),
  pkg('fd_port_contracts', deps: {'fd_application', 'fd_domain', 'test'}),
  pkg(
    'fd_data',
    deps: {'fd_domain', 'fd_application', 'http'},
    devDeps: {'fd_inference', 'fd_port_contracts', 'test'},
  ),
  pkg('fd_inference', deps: {'fd_domain', 'fd_application'}),
  pkg('fd_content', deps: {'fd_domain', 'fd_application'}),
  pkg('fd_ui_kit', deps: {'flutter'}),
  pkg(
    'fd_farmer_ui',
    deps: {'flutter', 'fd_application', 'fd_domain', 'fd_ui_kit'},
  ),
  pkg(
    'farmer_app',
    deps: {'flutter', 'fd_farmer_ui', 'fd_data', 'fd_content', 'fd_inference'},
  ),
];

List<String> checkWith(PackageSpec replacement) => checkLayers([
  for (final p in intended) p.name == replacement.name ? replacement : p,
]);

void main() {
  test('the intended layering has no violations', () {
    expect(checkLayers(intended), isEmpty);
  });

  test('fd_domain depends only on its allowlist', () {
    expect(checkWith(pkg('fd_domain', deps: {'crypto', 'http'})), [
      contains('fd_domain depends on http'),
    ]);
  });

  test('fd_domain may not depend on Flutter', () {
    expect(checkWith(pkg('fd_domain', deps: {'flutter'})), [
      contains('fd_domain depends on flutter'),
    ]);
  });

  test('fd_application may not depend on an adapter', () {
    expect(checkWith(pkg('fd_application', deps: {'fd_domain', 'fd_data'})), [
      contains('fd_application depends on fd_data'),
    ]);
  });

  test('pure packages may not import dart:io', () {
    expect(
      checkWith(
        pkg(
          'fd_domain',
          deps: {'crypto'},
          imports: {
            'lib/src/a.dart': {'dart:io'},
          },
        ),
      ),
      [contains('fd_domain: lib/src/a.dart imports dart:io')],
    );
  });

  test('pure packages may not import Flutter or an adapter', () {
    expect(
      checkWith(
        pkg(
          'fd_application',
          deps: {'fd_domain'},
          imports: {
            'lib/src/b.dart': {
              'package:flutter/foundation.dart',
              'package:fd_data/fd_data.dart',
            },
          },
        ),
      ),
      unorderedEquals([
        contains('imports package:flutter/foundation.dart'),
        contains('imports package:fd_data/fd_data.dart'),
      ]),
    );
  });

  test('the presentation package may not depend on an adapter', () {
    expect(
      checkWith(
        pkg(
          'fd_farmer_ui',
          deps: {'flutter', 'fd_application', 'fd_domain', 'fd_data'},
        ),
      ),
      [contains('fd_farmer_ui depends on adapter fd_data')],
    );
  });

  test('the UI kit may not depend on the application layer', () {
    expect(checkWith(pkg('fd_ui_kit', deps: {'flutter', 'fd_application'})), [
      contains('fd_ui_kit depends on fd_application'),
    ]);
  });

  test('adapters may not depend on each other at runtime', () {
    expect(
      checkWith(
        pkg('fd_data', deps: {'fd_domain', 'fd_application', 'fd_inference'}),
      ),
      [contains('fd_data depends on adapter fd_inference')],
    );
  });

  test('no package depends on an app', () {
    expect(checkWith(pkg('fd_content', deps: {'fd_domain', 'farmer_app'})), [
      contains('fd_content depends on app farmer_app'),
    ]);
  });

  test(
    'fd_port_contracts is test-only: a runtime dependency is a violation',
    () {
      expect(
        checkLayers([
          pkg(
            'fd_data',
            deps: {'fd_domain', 'fd_application', 'fd_port_contracts'},
          ),
        ]),
        ['fd_data depends on test-only fd_port_contracts'],
      );
    },
  );

  test('a screen package depending on fd_platform is a violation', () {
    expect(
      checkLayers([
        pkg(
          'fd_farmer_ui',
          deps: {'fd_application', 'fd_domain', 'fd_ui_kit', 'fd_platform'},
        ),
      ]),
      ['fd_farmer_ui depends on adapter fd_platform'],
    );
  });

  test('the real workspace passes', () {
    expect(checkLayers(loadWorkspace(Directory.current)), isEmpty);
  });
}
