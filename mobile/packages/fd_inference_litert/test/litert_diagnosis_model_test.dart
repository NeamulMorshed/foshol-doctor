import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter_test/flutter_test.dart';

// The delivered label order (rice-v0.1.0/labels.json), verbatim.
const _labels = [
  'bacterial_leaf_blight',
  'brown_spot',
  'leaf_blast',
  'tungro',
  'healthy',
  'not_rice_leaf',
];

final class _FakeDownscaler implements Downscaler {
  const _FakeDownscaler();

  @override
  Future<RgbImage> load(String jpegPath, {required int size}) async =>
      RgbImage(width: size, height: size, rgb: Uint8List(size * size * 3));
}

final class _FakeTensorRunner implements TensorRunner {
  _FakeTensorRunner(this._output);

  final List<double> _output;
  var runCount = 0;
  var closed = false;

  @override
  Future<List<double>> run(Float32List input) async {
    runCount++;
    return _output;
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

List<double> _referenceSoftmax(List<double> logits) {
  final maxLogit = logits.reduce(math.max);
  final exps = [for (final l in logits) math.exp(l - maxLogit)];
  final sum = exps.fold<double>(0, (a, b) => a + b);
  return [for (final e in exps) e / sum];
}

void main() {
  final input = ModelInput(
    imagePath: 'unused-for-the-fake-downscaler.jpg',
    cropId: 'rice',
    evidenceType: EvidenceType.leafCloseup,
  );

  test('scores are keyed by label, matching index 3 -> tungro, 5 -> '
      'not_rice_leaf for the delivered order', () async {
    final logits = [1.0, 2.0, 3.0, 100.0, 4.0, 50.0];
    final model = LiteRtDiagnosisModel(
      modelVersion: 'rice-v0.1.0',
      labels: _labels,
      openRunner: () async => _FakeTensorRunner(logits),
      downscaler: const _FakeDownscaler(),
    );

    final scores = await model.score(input);
    final expected = _referenceSoftmax(logits);

    expect(scores.scores.keys.toSet(), _labels.toSet());
    for (var i = 0; i < _labels.length; i++) {
      expect(scores.scores[_labels[i]], closeTo(expected[i], 1e-9));
    }
    // index 3 is the far-largest logit, index 5 the second-largest.
    expect(scores.scores['tungro'], expected[3]);
    expect(scores.scores['not_rice_leaf'], expected[5]);
  });

  test('sets modelVersion and a non-negative latencyMs', () async {
    final model = LiteRtDiagnosisModel(
      modelVersion: 'rice-v0.1.0',
      labels: _labels,
      openRunner: () async => _FakeTensorRunner(List.filled(6, 0.0)),
      downscaler: const _FakeDownscaler(),
    );

    final scores = await model.score(input);

    expect(scores.modelVersion, 'rice-v0.1.0');
    expect(scores.latencyMs, greaterThanOrEqualTo(0));
    expect(scores.observedSigns, isEmpty);
  });

  test('a runner output whose length is not labels.length throws '
      'StateError', () async {
    final model = LiteRtDiagnosisModel(
      modelVersion: 'rice-v0.1.0',
      labels: _labels,
      openRunner: () async => _FakeTensorRunner([0.1, 0.2, 0.3]),
      downscaler: const _FakeDownscaler(),
    );

    expect(() => model.score(input), throwsA(isA<StateError>()));
  });

  test('the runner is opened once across three scores and on warmUp', () async {
    var opens = 0;
    final runner = _FakeTensorRunner(List.filled(6, 1.0));
    final model = LiteRtDiagnosisModel(
      modelVersion: 'rice-v0.1.0',
      labels: _labels,
      openRunner: () async {
        opens++;
        return runner;
      },
      downscaler: const _FakeDownscaler(),
    );

    expect(opens, 0, reason: 'openRunner is lazy: not opened by construction');

    await model.warmUp();
    await model.score(input);
    await model.score(input);
    await model.score(input);

    expect(opens, 1);
    // warmUp's own zero-tensor run, plus the three explicit scores.
    expect(runner.runCount, 4);
  });

  test('a failed open is not cached: the next call retries it (Task 4 fix '
      'round 1, item 3)', () async {
    var opens = 0;
    final runner = _FakeTensorRunner(List.filled(6, 1.0));
    final model = LiteRtDiagnosisModel(
      modelVersion: 'rice-v0.1.0',
      labels: _labels,
      openRunner: () async {
        opens++;
        if (opens == 1) {
          throw StateError('first open fails');
        }
        return runner;
      },
      downscaler: const _FakeDownscaler(),
    );

    await expectLater(model.score(input), throwsA(isA<StateError>()));
    final scores = await model.score(input);

    expect(opens, 2);
    expect(scores.scores.keys.toSet(), _labels.toSet());
  });

  test('concurrent first calls still share one open', () async {
    var opens = 0;
    final runner = _FakeTensorRunner(List.filled(6, 1.0));
    final model = LiteRtDiagnosisModel(
      modelVersion: 'rice-v0.1.0',
      labels: _labels,
      openRunner: () async {
        opens++;
        return runner;
      },
      downscaler: const _FakeDownscaler(),
    );

    await Future.wait([model.score(input), model.score(input)]);

    expect(opens, 1);
  });
}
