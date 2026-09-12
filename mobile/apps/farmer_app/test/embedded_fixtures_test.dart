// Host test for Task 5 fix round 1, item 2 (controller ruling).
//
// integration_test/model_litert_test.dart decodes each embed in
// integration_test/fixtures.dart and checks it against the sha256 stored
// right next to it in that same generated file. That only catches the
// base64 and its adjacent sha256 disagreeing with each other (e.g. a
// corrupted or partial paste while regenerating fixtures.dart) — since both
// values come from the same generation run, it can't prove fixtures.dart
// still matches mobile/packages/fd_inference_litert/test/fixtures/. A stale
// regenerate (run against an old copy of that directory, say) would carry a
// matching-but-wrong base64+sha256 pair and pass that check every time.
//
// This test closes that gap. It runs on the host (`flutter test`, part of
// CI), so — unlike the on-device integration test — it can read the real
// fixture files directly, and it does: for every embedded fixture (the 3
// synthetic JPEGs and reference.json), it checks the real file's own sha256
// against fixtures.dart's embedded sha256, and that the embedded base64
// decodes to the exact same bytes as the real file. Regenerate
// integration_test/fixtures.dart (see the generating command at the top of
// that file) whenever mobile/packages/fd_inference_litert/test/fixtures/
// changes; this test is what catches forgetting to.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:flutter_test/flutter_test.dart';

import '../integration_test/fixtures.dart';

// Relative to this package's own directory (farmer_app's cwd when `flutter
// test` runs), matching the sibling package layout under mobile/packages/.
const _realFixturesDir = '../../packages/fd_inference_litert/test/fixtures';

void main() {
  test('every embedded fixture JPEG matches the committed file', () {
    for (final fixture in fixtureJpegs) {
      final realFile = File('$_realFixturesDir/${fixture.name}');
      final realBytes = realFile.readAsBytesSync();
      final realSha256 = sha256.convert(realBytes).toString();

      expect(
        fixture.sha256,
        realSha256,
        reason:
            "fixtures.dart's embedded sha256 for ${fixture.name} no longer "
            'matches ${realFile.path} — regenerate fixtures.dart (see the '
            'generating command at the top of that file).',
      );

      final decoded = base64Decode(fixture.base64);
      expect(
        decoded,
        realBytes,
        reason:
            "fixtures.dart's embedded base64 for ${fixture.name} does not "
            'decode to the same bytes as ${realFile.path} — regenerate '
            'fixtures.dart.',
      );
    }
  });

  test('the embedded reference.json matches the committed file', () {
    final realFile = File('$_realFixturesDir/reference.json');
    final realBytes = realFile.readAsBytesSync();
    final realSha256 = sha256.convert(realBytes).toString();

    expect(
      referenceJsonSha256,
      realSha256,
      reason:
          "fixtures.dart's embedded sha256 for reference.json no longer "
          'matches ${realFile.path} — regenerate fixtures.dart.',
    );

    final decoded = base64Decode(referenceJsonBase64);
    expect(
      decoded,
      realBytes,
      reason:
          "fixtures.dart's embedded base64 for reference.json does not "
          'decode to the same bytes as ${realFile.path} — regenerate '
          'fixtures.dart.',
    );
  });
}
