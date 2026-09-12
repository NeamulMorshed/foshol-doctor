import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter_test/flutter_test.dart';

// The five problem IDs the content pack has today; leaf_blast has no
// content, so it's the expected extraLabels entry (Task 3 brief).
const _contentProblemIds = {
  'bacterial_leaf_blight',
  'brown_spot',
  'tungro',
  'healthy',
  'not_rice_leaf',
};

const _labels = [
  'bacterial_leaf_blight',
  'brown_spot',
  'leaf_blast',
  'tungro',
  'healthy',
  'not_rice_leaf',
];

Uint8List _utf8Json(Object? value) =>
    Uint8List.fromList(utf8.encode(jsonEncode(value)));

// Builds a valid in-memory pack, keyed by file name, and returns a `read`
// callback over it. `lock`/`evalReport`/`calibration` replace those files'
// whole JSON object (to build malformed-field cases); `overrides` replaces
// individual file contents wholesale (or removes them, when mapped to
// null) to construct each failure case.
Future<Uint8List?> Function(String) _pack({
  List<String> labels = _labels,
  bool gated = true,
  Map<String, Object?>? lock,
  Map<String, Object?>? evalReport,
  Map<String, Object?>? calibration,
  Map<String, Uint8List?> overrides = const {},
}) {
  final modelBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
  final files = <String, Uint8List?>{
    'labels.json': _utf8Json(labels),
    'calibration.json': _utf8Json(
      calibration ??
          {
            'temperature': 1.0,
            'default_floor': 0.6,
            'bands': {'very_sure': 0.85, 'fairly_sure': 0.65},
            'class_floors': <String, Object?>{},
            'out_of_scope_id': 'not_rice_leaf',
          },
    ),
    'eval_report.json': _utf8Json(
      evalReport ?? {'model_version': 'rice-v0.1.0', 'gated': gated},
    ),
    'model.lock': _utf8Json(
      lock ??
          {
            'file': 'model.tflite',
            'sha256': '${sha256.convert(modelBytes)}',
            'size': modelBytes.length,
          },
    ),
    'model.tflite': modelBytes,
    ...overrides,
  };
  return (name) async => files[name];
}

void main() {
  group('loadModelPack', () {
    test(
      'a complete pack loads, with extraLabels against the content pack',
      () async {
        final result = await loadModelPack(
          read: _pack(),
          contentProblemIds: _contentProblemIds,
          allowUngated: false,
        );

        final loaded = result as LoadedModelPack;
        expect(loaded.modelVersion, 'rice-v0.1.0');
        expect(loaded.labels, _labels);
        expect(loaded.calibration.verySureAt, 0.85);
        expect(loaded.modelBytes, [1, 2, 3, 4, 5]);
        expect(loaded.extraLabels, {'leaf_blast'});
      },
    );

    test('a missing model.tflite gives MissingFile', () async {
      final result = await loadModelPack(
        read: _pack(overrides: {'model.tflite': null}),
        contentProblemIds: _contentProblemIds,
        allowUngated: false,
      );

      expect(
        result,
        isA<RefusedModelPack>().having(
          (r) => r.reason,
          'reason',
          const MissingFile('model.tflite'),
        ),
      );
    });

    test('a missing model.lock gives MissingFile before any hashing', () async {
      final result = await loadModelPack(
        read: _pack(overrides: {'model.lock': null}),
        contentProblemIds: _contentProblemIds,
        allowUngated: false,
      );

      expect(
        result,
        isA<RefusedModelPack>().having(
          (r) => r.reason,
          'reason',
          const MissingFile('model.lock'),
        ),
      );
    });

    test('a missing eval_report.json gives MissingFile', () async {
      final result = await loadModelPack(
        read: _pack(overrides: {'eval_report.json': null}),
        contentProblemIds: _contentProblemIds,
        allowUngated: false,
      );

      expect(
        result,
        isA<RefusedModelPack>().having(
          (r) => r.reason,
          'reason',
          const MissingFile('eval_report.json'),
        ),
      );
    });

    test('a missing labels.json gives MissingFile', () async {
      final result = await loadModelPack(
        read: _pack(overrides: {'labels.json': null}),
        contentProblemIds: _contentProblemIds,
        allowUngated: false,
      );

      expect(
        result,
        isA<RefusedModelPack>().having(
          (r) => r.reason,
          'reason',
          const MissingFile('labels.json'),
        ),
      );
    });

    test('a missing calibration.json gives MissingFile', () async {
      final result = await loadModelPack(
        read: _pack(overrides: {'calibration.json': null}),
        contentProblemIds: _contentProblemIds,
        allowUngated: false,
      );

      expect(
        result,
        isA<RefusedModelPack>().having(
          (r) => r.reason,
          'reason',
          const MissingFile('calibration.json'),
        ),
      );
    });

    test('one flipped byte gives HashMismatch', () async {
      final flipped = Uint8List.fromList([1, 2, 3, 4, 99]);
      final result = await loadModelPack(
        read: _pack(overrides: {'model.tflite': flipped}),
        contentProblemIds: _contentProblemIds,
        allowUngated: false,
      );

      expect(result, isA<RefusedModelPack>());
      final reason = (result as RefusedModelPack).reason as HashMismatch;
      expect(reason.expected, '${sha256.convert([1, 2, 3, 4, 5])}');
      expect(reason.actual, '${sha256.convert(flipped)}');
    });

    test(
      'a size mismatch also gives HashMismatch, with both sha256 values',
      () async {
        final shorter = Uint8List.fromList([1, 2, 3, 4]);
        final result = await loadModelPack(
          read: _pack(overrides: {'model.tflite': shorter}),
          contentProblemIds: _contentProblemIds,
          allowUngated: false,
        );

        expect(result, isA<RefusedModelPack>());
        final reason = (result as RefusedModelPack).reason as HashMismatch;
        expect(reason.expected, '${sha256.convert([1, 2, 3, 4, 5])}');
        expect(reason.actual, '${sha256.convert(shorter)}');
      },
    );

    test('content with an extra problem gives LabelsMissingProblems', () async {
      final result = await loadModelPack(
        read: _pack(),
        contentProblemIds: {..._contentProblemIds, 'sheath_blight'},
        allowUngated: false,
      );

      expect(
        result,
        isA<RefusedModelPack>().having(
          (r) => r.reason,
          'reason',
          const LabelsMissingProblems({'sheath_blight'}),
        ),
      );
    });

    test('gated: false with allowUngated: false gives Ungated', () async {
      final result = await loadModelPack(
        read: _pack(gated: false),
        contentProblemIds: _contentProblemIds,
        allowUngated: false,
      );

      expect(
        result,
        isA<RefusedModelPack>().having(
          (r) => r.reason,
          'reason',
          const Ungated(),
        ),
      );
    });

    test('gated: false with allowUngated: true loads', () async {
      final result = await loadModelPack(
        read: _pack(gated: false),
        contentProblemIds: _contentProblemIds,
        allowUngated: true,
      );

      expect(result, isA<LoadedModelPack>());
    });

    test('malformed JSON throws FormatException, not a refusal', () async {
      final badLabels = Uint8List.fromList(utf8.encode('not json'));
      final read = _pack(overrides: {'labels.json': badLabels});

      expect(
        () => loadModelPack(
          read: read,
          contentProblemIds: _contentProblemIds,
          allowUngated: false,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('a calibration.json missing "bands" throws FormatException', () async {
      final read = _pack(
        calibration: {
          'temperature': 1.0,
          'default_floor': 0.6,
          'class_floors': <String, Object?>{},
          'out_of_scope_id': 'not_rice_leaf',
        },
      );

      expect(
        () => loadModelPack(
          read: read,
          contentProblemIds: _contentProblemIds,
          allowUngated: false,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('a calibration.json with a non-numeric temperature throws '
        'FormatException', () async {
      final read = _pack(
        calibration: {
          'temperature': 'hot',
          'default_floor': 0.6,
          'bands': {'very_sure': 0.85, 'fairly_sure': 0.65},
        },
      );

      expect(
        () => loadModelPack(
          read: read,
          contentProblemIds: _contentProblemIds,
          allowUngated: false,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    // Each required field is validated right after decoding, before any
    // refusal is decided — so a pack defect reads the same regardless of
    // whether model.tflite happens to be present on this device (fix
    // round 1, finding 2).
    group('required fields are validated before any refusal, even when '
        'model.tflite is absent', () {
      void expectFormatException(Future<Uint8List?> Function(String) read) {
        expect(
          () => loadModelPack(
            read: read,
            contentProblemIds: _contentProblemIds,
            allowUngated: false,
          ),
          throwsA(isA<FormatException>()),
        );
      }

      test('model.lock missing "file"', () {
        expectFormatException(
          _pack(
            lock: {'sha256': 'deadbeef', 'size': 5},
            overrides: {'model.tflite': null},
          ),
        );
      });

      test('model.lock missing "sha256"', () {
        expectFormatException(
          _pack(
            lock: {'file': 'model.tflite', 'size': 5},
            overrides: {'model.tflite': null},
          ),
        );
      });

      test('model.lock missing "size"', () {
        expectFormatException(
          _pack(
            lock: {'file': 'model.tflite', 'sha256': 'deadbeef'},
            overrides: {'model.tflite': null},
          ),
        );
      });

      test('eval_report.json missing "model_version"', () {
        expectFormatException(
          _pack(evalReport: {'gated': true}, overrides: {'model.tflite': null}),
        );
      });

      test('eval_report.json missing "gated"', () {
        expectFormatException(
          _pack(
            evalReport: {'model_version': 'rice-v0.1.0'},
            overrides: {'model.tflite': null},
          ),
        );
      });
    });
  });

  group('the committed rice-v0.1.0 pack', () {
    // Read from disk, relative to this package's directory (Task 3 controller
    // ruling 6). model.tflite is gitignored: present locally, absent in CI.
    const packDir = '../../apps/farmer_app/assets/models/rice-v0.1.0';

    Future<Uint8List?> read(String name) async {
      final file = File('$packDir/$name');
      return file.existsSync() ? file.readAsBytes() : null;
    }

    test('loads the committed JSON shapes for real', () async {
      final result = await loadModelPack(
        read: read,
        contentProblemIds: _contentProblemIds,
        allowUngated: true,
      );

      if (!File('$packDir/model.tflite').existsSync()) {
        // CI: model.tflite is gitignored and absent.
        expect(
          result,
          isA<RefusedModelPack>().having(
            (r) => r.reason,
            'reason',
            const MissingFile('model.tflite'),
          ),
        );
        return;
      }

      final loaded = result as LoadedModelPack;
      expect(loaded.modelVersion, 'rice-v0.1.0');
      expect(loaded.extraLabels, {'leaf_blast'});
    });
  });
}
