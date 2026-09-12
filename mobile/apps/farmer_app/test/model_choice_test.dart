import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' show sha256;
import 'package:farmer_app/bootstrap/model_pack.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// chooseModel is pure (Task 4 brief): the five cases below never touch an
// AssetBundle. The last brief case ("prod with rice -> Ungated, loader
// called with allowUngated: false") is instead exercised against loadModels
// further down, since chooseModel never sees allowUngated itself.

const _contentProblemIds = {
  'bacterial_leaf_blight',
  'brown_spot',
  'tungro',
  'healthy',
  'not_rice_leaf',
};

LoadedModelPack _loadedRice({String modelVersion = 'rice-v0.1.0'}) =>
    LoadedModelPack(
      modelVersion: modelVersion,
      labels: const [
        'bacterial_leaf_blight',
        'brown_spot',
        'leaf_blast',
        'tungro',
        'healthy',
        'not_rice_leaf',
      ],
      calibration: const Calibration(
        temperature: 1,
        defaultFloor: 0.6,
        verySureAt: 0.85,
        fairlySureAt: 0.65,
      ),
      modelBytes: Uint8List(0),
      extraLabels: const {'leaf_blast'},
    );

void main() {
  group('chooseModel', () {
    test('prod chooses the placeholder, even when rice loaded', () {
      final choice = chooseModel(
        flavor: 'prod',
        override: '',
        rice: _loadedRice(),
      );

      expect(choice.activeVersion, placeholderChoice);
      expect(choice.fallbackReason, isNull);
    });

    test('dev with a loaded rice pack chooses rice-v0.1.0', () {
      final choice = chooseModel(
        flavor: 'dev',
        override: '',
        rice: _loadedRice(),
      );

      expect(choice.activeVersion, 'rice-v0.1.0');
      expect(choice.fallbackReason, isNull);
    });

    test(
      'dev with a refused rice pack falls back to the placeholder, with a reason',
      () {
        final choice = chooseModel(
          flavor: 'dev',
          override: '',
          rice: const RefusedModelPack(MissingFile('model.tflite')),
        );

        expect(choice.activeVersion, placeholderChoice);
        expect(
          choice.fallbackReason,
          'rice-v0.1.0 refused: missing model.tflite',
        );
      },
    );

    test('staging with FASOL_MODEL=placeholder forces the placeholder', () {
      final choice = chooseModel(
        flavor: 'staging',
        override: 'placeholder',
        rice: _loadedRice(),
      );

      expect(choice.activeVersion, placeholderChoice);
      expect(choice.fallbackReason, isNull);
    });

    test(
      'an unknown FASOL_MODEL falls back to the flavor default, naming the value',
      () {
        final choice = chooseModel(
          flavor: 'dev',
          override: 'nonsense',
          rice: _loadedRice(),
        );

        expect(choice.activeVersion, 'rice-v0.1.0');
        expect(choice.fallbackReason, contains('nonsense'));
      },
    );
  });

  group('loadModels', () {
    // The committed pack's labels/calibration/eval_report — everything but
    // model.tflite, which is gitignored (8.45 MB) and faked here instead
    // (Task 4 controller ruling 9), with a model.lock whose sha256 matches
    // the fake bytes.
    const packDir = 'assets/models/rice-v0.1.0';

    Uint8List readCommitted(String name) =>
        File('$packDir/$name').readAsBytesSync();

    _FakeBundle bundle({Map<String, Uint8List?> overrides = const {}}) {
      final modelBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
      final lock = Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'file': 'model.tflite',
            'sha256': '${sha256.convert(modelBytes)}',
            'size': modelBytes.length,
          }),
        ),
      );
      final files = <String, Uint8List?>{
        'assets/models/placeholder/model.json': File(
          'assets/models/placeholder/model.json',
        ).readAsBytesSync(),
        'assets/models/placeholder/calibration.json': File(
          'assets/models/placeholder/calibration.json',
        ).readAsBytesSync(),
        'assets/models/rice-v0.1.0/labels.json': readCommitted('labels.json'),
        'assets/models/rice-v0.1.0/calibration.json': readCommitted(
          'calibration.json',
        ),
        'assets/models/rice-v0.1.0/eval_report.json': readCommitted(
          'eval_report.json',
        ),
        'assets/models/rice-v0.1.0/model.lock': lock,
        'assets/models/rice-v0.1.0/model.tflite': modelBytes,
        ...overrides,
      };
      return _FakeBundle({
        for (final entry in files.entries)
          if (entry.value != null) entry.key: entry.value!,
      });
    }

    // debugPrint is a mutable global in Flutter; capturing it here (instead
    // of leaving it real) keeps the M6 extraLabels line and the ruling-6
    // stack-trace dump out of the test run's console (fix round 1, item 2:
    // "no stray output should remain") while still letting a test assert on
    // what would have been printed.
    final originalDebugPrint = debugPrint;
    late List<String> debugLines;

    setUp(() {
      debugLines = [];
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) debugLines.add(message);
      };
    });

    tearDown(() {
      debugPrint = originalDebugPrint;
    });

    test('prod: the rice pack is Ungated, the loader never reads model.tflite, '
        'and only the placeholder is installed', () async {
      final fake = bundle();
      final reported = <String>[];

      final registry = await loadModels(
        fake,
        contentProblemIds: _contentProblemIds,
        flavor: 'prod',
        override: '',
        allowUngated: false,
        report: reported.add,
      );

      expect(registry.activeVersion, 'placeholder-0.1.0');
      expect(await registry.forVersion('rice-v0.1.0'), isNull);
      expect(
        fake.requested,
        isNot(contains('assets/models/rice-v0.1.0/model.tflite')),
      );
      // prod choosing the placeholder is policy, not a fallback (Task 4
      // controller ruling 5) — nothing gets reported for it.
      expect(reported, isEmpty);
    });

    test(
      'dev: the fake pack loads and both versions are installed, rice active, '
      'with a LiteRtDiagnosisModel wired to the pack\'s own labels',
      () async {
        final fake = bundle();

        final registry = await loadModels(
          fake,
          contentProblemIds: _contentProblemIds,
          flavor: 'dev',
          override: '',
          allowUngated: true,
        );

        expect(registry.activeVersion, 'rice-v0.1.0');
        final rice = await registry.forVersion('rice-v0.1.0');
        expect(rice, isNotNull);
        expect(rice!.model, isA<LiteRtDiagnosisModel>());
        final expectedLabels =
            (jsonDecode(utf8.decode(readCommitted('labels.json'))) as List)
                .cast<String>();
        expect((rice.model as LiteRtDiagnosisModel).labels, expectedLabels);
        expect(await registry.forVersion('placeholder-0.1.0'), isNotNull);

        // M6: labels the model knows that the content pack has nothing to
        // show for yet are logged once, not silently dropped.
        expect(debugLines, hasLength(1));
        expect(debugLines.single, contains('leaf_blast'));
      },
    );

    test(
      // Task 4 fix round 1, item 1: a case opened on rice-v0.1.0 must still
      // resolve it even when the *new* active model is the placeholder —
      // amendment-05 M10 (a version-keyed registry holds both models so
      // pinned cases still resolve).
      'dev with FASOL_MODEL=placeholder: the placeholder is active, but '
      'rice-v0.1.0 stays installed for cases pinned to it',
      () async {
        final fake = bundle();

        final registry = await loadModels(
          fake,
          contentProblemIds: _contentProblemIds,
          flavor: 'dev',
          override: 'placeholder',
          allowUngated: true,
        );

        expect(registry.activeVersion, 'placeholder-0.1.0');
        expect(await registry.forVersion('rice-v0.1.0'), isNotNull);
      },
    );

    test(
      // Controller ruling 6: loadModels must catch any throwable from
      // loading the rice pack, not just FormatException.
      'a rice pack that throws while loading falls back to the placeholder, '
      'with a reason',
      () async {
        final fake = bundle(
          overrides: {
            'assets/models/rice-v0.1.0/calibration.json': Uint8List.fromList(
              utf8.encode('not json'),
            ),
          },
        );
        final reported = <String>[];

        final registry = await loadModels(
          fake,
          contentProblemIds: _contentProblemIds,
          flavor: 'dev',
          override: '',
          allowUngated: true,
          report: reported.add,
        );

        expect(registry.activeVersion, 'placeholder-0.1.0');
        expect(await registry.forVersion('rice-v0.1.0'), isNull);
        expect(reported, hasLength(1));
        expect(reported.single, contains('rice-v0.1.0'));
      },
    );

    test('a fallback reason is reported exactly once', () async {
      final fake = bundle();
      final reported = <String>[];

      await loadModels(
        fake,
        contentProblemIds: _contentProblemIds,
        flavor: 'dev',
        override: 'nonsense',
        allowUngated: true,
        report: reported.add,
      );

      expect(reported, hasLength(1));
      expect(reported.single, contains('nonsense'));
    });
  });
}

class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this._files);

  final Map<String, Uint8List> _files;
  final List<String> requested = [];

  @override
  Future<ByteData> load(String key) async {
    requested.add(key);
    final bytes = _files[key];
    if (bytes == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(bytes);
  }
}
