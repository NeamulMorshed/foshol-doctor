// On-device parity and latency for the Stage 1 rice model (amendment-05,
// Task 5). Runs only on a real device/emulator — `NativeDownscaler` needs a
// platform channel (`flutter_image_compress`) that a bare `flutter test`
// can't provide. Run with:
//
//   cd mobile/apps/farmer_app
//   fvm flutter test integration_test/model_litert_test.dart --flavor dev -d <device>
//
// `--flavor dev` matters: `assets/models/rice-v0.1.0/` is only bundled for
// the `dev` and `staging` flavors (pubspec.yaml), and this test reads the
// model straight out of the app's own assets — it never touches the host's
// `mobile/packages/fd_inference_litert/test/fixtures/` (an integration_test
// target can't see host files). The three synthetic fixtures and
// `reference.json` are embedded as base64 in `fixtures.dart` instead; see
// that file for how they were generated. This test decodes each embed and
// checks it against the sha256 stored alongside it in `fixtures.dart` (below),
// which catches the embed corrupting in transit but not `fixtures.dart` going
// stale against the real files — `test/embedded_fixtures_test.dart` (a host
// test) checks that independently.
//
// What this proves, per amendment-05 M8 and Task 5's brief:
//   - the pack's real labels + `LiteRtRunner` + `NativeDownscaler`, on an
//     actual Android decoder, agree with the Python reference
//     (`ml`'s PIL-decode + PIL-resize + onnxruntime pipeline) within 0.02 on
//     every probability, for all three synthetic fixtures;
//   - cold (open + first score) and warm (median of 10) latency, and the
//     cost of `loadModelPack` reading + hashing the 8.45 MB model out of
//     the app's assets — all informational (ADR-0002 S2), not gated here;
//   - an informational comparison of `NativeDownscaler` vs `ImageDownscaler`
//     on a larger, structured 1600x1200 photo (never asserted).
//
// Nothing here touches the network (offline-first). The 0.02 tolerance is
// never loosened.

// This test's whole point is to print its measurements (the parity table,
// cold/warm latency, loadModelPack timing, the large-image comparison) for
// a human to read in the run's output — so `print` is deliberate here, not
// leftover debugging.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';

import 'fixtures.dart';

// The dev/staging content pack's problem IDs today (Task 5 controller
// ruling 4) — `leaf_blast` has no content yet (amendment-05 F4/M6), so it's
// deliberately excluded here, matching what `loadModels` passes in
// `bootstrap/model_pack.dart`.
const _devContentProblemIds = {
  'bacterial_leaf_blight',
  'brown_spot',
  'tungro',
  'healthy',
  'not_rice_leaf',
};

const _riceAssetRoot = 'assets/models/rice-v0.1.0';

Future<Uint8List?> _readRiceAsset(String name) async {
  try {
    final data = await rootBundle.load('$_riceAssetRoot/$name');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}

String _sha256Of(Uint8List bytes) => sha256.convert(bytes).toString();

/// Decodes one embedded fixture and checks its sha256 against
/// [expectedSha256] — the sha256 stored alongside [base64Data] in
/// `fixtures.dart`. This catches [base64Data] and [expectedSha256]
/// disagreeing with each other (e.g. a corrupted or partial paste while
/// regenerating `fixtures.dart`); since both come from the same generation
/// run, it can't by itself prove `fixtures.dart` is still current against
/// the real `mobile/packages/fd_inference_litert/test/fixtures/` files —
/// `mobile/apps/farmer_app/test/embedded_fixtures_test.dart` (a host test)
/// checks that independently, against the files on disk.
Uint8List _decodeChecked(
  String name,
  String base64Data,
  String expectedSha256,
) {
  final bytes = base64Decode(base64Data);
  final actual = _sha256Of(bytes);
  if (actual != expectedSha256) {
    throw StateError(
      'fixtures.dart is internally inconsistent for $name: the sha256 next '
      'to its base64 is $expectedSha256 but the decoded bytes hash to '
      '$actual. Regenerate fixtures.dart from '
      'mobile/packages/fd_inference_litert/test/fixtures/.',
    );
  }
  return bytes;
}

String _fmt(double v) => v.toStringAsFixed(6);

void _printParityTable(
  String fixtureName,
  String expectedTop,
  String actualTop,
  Map<String, double> expectedProbs,
  Map<String, double> actualProbs,
) {
  print(
    '--- parity: $fixtureName (reference top: $expectedTop, measured top: $actualTop) ---',
  );
  final header = 'label'.padRight(24);
  final referenceCol = 'reference'.padRight(14);
  final measuredCol = 'measured'.padRight(14);
  print('$header$referenceCol$measuredCol|diff|');
  final labels = expectedProbs.keys.toList()..sort();
  for (final label in labels) {
    final expected = expectedProbs[label]!;
    final actual = actualProbs[label] ?? double.nan;
    final diff = (actual - expected).abs();
    final labelCol = label.padRight(24);
    final expectedCol = _fmt(expected).padRight(14);
    final actualCol = _fmt(actual).padRight(14);
    print('$labelCol$expectedCol$actualCol${_fmt(diff)}');
  }
}

// A structured, non-uniform 1600x1200 JPEG (a horizontal/vertical gradient
// plus a solid contrasting block) for the informational large-image check
// (Task 5 controller ruling 5). 1600x1200, not 4000x3000: `pilBilinearResize`
// copies to Float64, and 4000x3000 needs ~288 MB on a 2 GB emulator.
Uint8List _buildStructuredJpeg({required int width, required int height}) {
  final image = img.Image(width: width, height: height, numChannels: 3);
  for (var y = 0; y < height; y++) {
    final g = (255 * y / (height - 1)).round();
    for (var x = 0; x < width; x++) {
      final r = (255 * x / (width - 1)).round();
      final b = (x + y) % 256;
      image.setPixelRgb(x, y, r, g, b);
    }
  }
  // A solid contrasting block roughly in the middle third, so the image
  // isn't purely a smooth gradient.
  final blockLeft = width ~/ 4;
  final blockTop = height ~/ 4;
  final blockRight = blockLeft + width ~/ 2;
  final blockBottom = blockTop + height ~/ 2;
  for (var y = blockTop; y < blockBottom; y++) {
    for (var x = blockLeft; x < blockRight; x++) {
      image.setPixelRgb(x, y, 16, 220, 240);
    }
  }
  return img.encodeJpg(image, quality: 90);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('rice-v0.1.0 on-device: parity, latency and an informational '
      'large-image downscaler comparison', (tester) async {
    final platform = FdPlatform();
    final filesDir = await platform.filesDir();
    final testDir = Directory('$filesDir/model_test');
    if (testDir.existsSync()) {
      testDir.deleteSync(recursive: true);
    }
    testDir.createSync(recursive: true);

    try {
      // --- Fixtures: decode, hash-check, write to a writable folder ---
      final fixturePaths = <String, String>{};
      for (final fixture in fixtureJpegs) {
        final bytes = _decodeChecked(
          fixture.name,
          fixture.base64,
          fixture.sha256,
        );
        final path = '${testDir.path}/${fixture.name}';
        File(path).writeAsBytesSync(bytes);
        fixturePaths[fixture.name] = path;
      }
      final referenceBytes = _decodeChecked(
        'reference.json',
        referenceJsonBase64,
        referenceJsonSha256,
      );
      final reference =
          jsonDecode(utf8.decode(referenceBytes)) as Map<String, dynamic>;

      // --- loadModelPack timing: the dev/staging start-up cost of ---
      // --- reading and hashing the 8.45 MB model out of app assets ---
      final packStopwatch = Stopwatch()..start();
      final packResult = await loadModelPack(
        read: _readRiceAsset,
        contentProblemIds: _devContentProblemIds,
        allowUngated: true,
      );
      packStopwatch.stop();
      print(
        'loadModelPack over app assets (dev flavor): '
        '${packStopwatch.elapsedMilliseconds} ms',
      );

      if (packResult is! LoadedModelPack) {
        fail(
          'rice-v0.1.0 pack was refused: '
          '${(packResult as RefusedModelPack).reason}. Is the model '
          'installed for this flavor (--flavor dev)?',
        );
      }
      final loaded = packResult;
      print(
        'loaded model pack: version=${loaded.modelVersion} '
        'labels=${loaded.labels} modelBytes=${loaded.modelBytes.length}',
      );

      final model = LiteRtDiagnosisModel(
        modelVersion: loaded.modelVersion,
        labels: loaded.labels,
        openRunner: () => LiteRtRunner.fromBytes(loaded.modelBytes),
        downscaler: const NativeDownscaler(),
      );

      ModelInput inputFor(String fixtureName) => ModelInput(
        imagePath: fixturePaths[fixtureName]!,
        cropId: 'rice',
        evidenceType: EvidenceType.leafCloseup,
      );

      // --- Cold: openRunner (lazy, on first score) + the first score ---
      final coldStopwatch = Stopwatch()..start();
      final coldScores = await model.score(inputFor('synthetic-1.jpg'));
      coldStopwatch.stop();
      print(
        'cold time (open + first score, synthetic-1.jpg): '
        '${coldStopwatch.elapsedMilliseconds} ms',
      );

      // --- Warm: median of 10 scores on the same fixture, runner already ---
      // --- open (the cold call above opened it) ---
      final warmLatenciesMs = <int>[];
      for (var i = 0; i < 10; i++) {
        final scores = await model.score(inputFor('synthetic-1.jpg'));
        warmLatenciesMs.add(scores.latencyMs);
      }
      final sortedWarm = [...warmLatenciesMs]..sort();
      final medianWarmMs = sortedWarm.length.isOdd
          ? sortedWarm[sortedWarm.length ~/ 2]
          : (sortedWarm[sortedWarm.length ~/ 2 - 1] +
                    sortedWarm[sortedWarm.length ~/ 2]) /
                2;
      print('10 warm score latencies (ms): $sortedWarm');
      print('median warm score latency: $medianWarmMs ms');

      // --- Parity: all 3 fixtures within 0.02 of reference.json ---
      final scoresByFixture = <String, ModelScores>{
        'synthetic-1.jpg': coldScores,
      };
      for (final name in ['synthetic-2.jpg', 'synthetic-3.jpg']) {
        scoresByFixture[name] = await model.score(inputFor(name));
      }

      for (final name in [
        'synthetic-1.jpg',
        'synthetic-2.jpg',
        'synthetic-3.jpg',
      ]) {
        final expected = reference[name] as Map<String, dynamic>;
        final expectedTop = expected['top'] as String;
        final expectedProbs = (expected['probs'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, (v as num).toDouble()),
        );

        final actualProbs = scoresByFixture[name]!.scores;
        final actualTop = actualProbs.entries
            .reduce((a, b) => a.value >= b.value ? a : b)
            .key;

        _printParityTable(
          name,
          expectedTop,
          actualTop,
          expectedProbs,
          actualProbs,
        );

        expect(
          actualTop,
          expectedTop,
          reason: '$name: top label should match reference.json',
        );
        for (final label in expectedProbs.keys) {
          final diff = (actualProbs[label]! - expectedProbs[label]!).abs();
          expect(
            diff,
            lessThanOrEqualTo(0.02),
            reason:
                '$name: $label differs from reference.json by $diff '
                '(must be <= 0.02)',
          );
        }
      }

      // --- Informational: NativeDownscaler vs ImageDownscaler on a ---
      // --- larger, structured photo. Never asserted (ruling 5). ---
      final largeJpeg = _buildStructuredJpeg(width: 1600, height: 1200);
      final largePath = '${testDir.path}/large-structured.jpg';
      File(largePath).writeAsBytesSync(largeJpeg);

      final diagnosticRunner = await LiteRtRunner.fromBytes(loaded.modelBytes);
      try {
        final nativeImage = await const NativeDownscaler().load(
          largePath,
          size: model.inputSize,
        );
        final nativeLogits = await diagnosticRunner.run(
          nhwcTensor(nativeImage),
        );
        final nativeProbs = softmax(nativeLogits);

        final imageImage = await const ImageDownscaler().load(
          largePath,
          size: model.inputSize,
        );
        final imageLogits = await diagnosticRunner.run(nhwcTensor(imageImage));
        final imageProbs = softmax(imageLogits);

        var maxDp = 0.0;
        for (var i = 0; i < nativeProbs.length; i++) {
          final dp = (nativeProbs[i] - imageProbs[i]).abs();
          if (dp > maxDp) maxDp = dp;
        }
        print(
          'large image (1600x1200) NativeDownscaler vs ImageDownscaler: '
          'max |dp| = $maxDp (informational only, not asserted)',
        );
      } finally {
        await diagnosticRunner.close();
      }
    } finally {
      if (testDir.existsSync()) {
        testDir.deleteSync(recursive: true);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
