import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  final vectors =
      (jsonDecode(
                File(
                  '../../../contracts/fixtures/v1/canonical/vectors.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>)['vectors']!
          as List<Object?>;

  for (final raw in vectors) {
    final vector = raw! as Map<String, Object?>;
    test('canonical form and hash for ${vector['canonical']}', () {
      final payload = vector['payload']! as Map<String, Object?>;
      expect(canonicalJson(payload), vector['canonical']);
      expect(canonicalSha256(payload), vector['sha256']);
    });
  }

  test(
    'key order does not change the hash, including nested maps and lists',
    () {
      expect(
        canonicalSha256({
          'b': 1,
          'a': {
            'y': 2,
            'x': [
              3,
              {'k': 'v', 'j': 'w'},
            ],
          },
        }),
        canonicalSha256({
          'a': {
            'x': [
              3,
              {'j': 'w', 'k': 'v'},
            ],
            'y': 2,
          },
          'b': 1,
        }),
      );
    },
  );
}
