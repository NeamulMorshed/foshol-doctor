import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'downscaler.dart';
import 'nhwc_tensor.dart';
import 'softmax.dart';
import 'tensor_runner.dart';

/// [DiagnosisModel] backed by the LiteRT rice model. Returns raw softmax
/// probabilities only (plan §4.1) — [DecisionPolicy] in `fd_domain` takes the
/// log and applies its own temperature.
final class LiteRtDiagnosisModel implements DiagnosisModel {
  LiteRtDiagnosisModel({
    required this.modelVersion,
    required List<String> labels,
    required Future<TensorRunner> Function() openRunner,
    required this.downscaler,
    this.inputSize = 224,
  }) : _labels = List.unmodifiable(labels),
       _openRunner = openRunner;

  @override
  final String modelVersion;
  final Downscaler downscaler;
  final int inputSize;

  final List<String> _labels;
  final Future<TensorRunner> Function() _openRunner;
  Future<TensorRunner>? _runner;

  Future<TensorRunner> _openOrReuseRunner() => _runner ??= _openRunner();

  /// Opens the runner (if not already open) and scores one all-zero tensor,
  /// so the first real [score] call doesn't pay the model's load cost.
  Future<void> warmUp() async {
    final runner = await _openOrReuseRunner();
    await runner.run(Float32List(inputSize * inputSize * 3));
  }

  @override
  Future<ModelScores> score(ModelInput input) async {
    final runner = await _openOrReuseRunner();

    final stopwatch = Stopwatch()..start();
    final image = await downscaler.load(input.imagePath, size: inputSize);
    final logits = await runner.run(nhwcTensor(image));
    stopwatch.stop();

    if (logits.length != _labels.length) {
      throw StateError(
        'LiteRT model returned ${logits.length} scores but '
        '${_labels.length} labels were configured.',
      );
    }

    final probs = softmax(logits);
    return ModelScores(
      modelVersion: modelVersion,
      scores: {for (var i = 0; i < _labels.length; i++) _labels[i]: probs[i]},
      latencyMs: stopwatch.elapsedMilliseconds,
    );
  }
}
