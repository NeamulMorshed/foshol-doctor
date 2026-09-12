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

  /// The pack's labels, in delivered order (Task 4 fix round 1, item 2d):
  /// bootstrap checks the installed model is wired up with the pack's own
  /// labels, never ones typed in library code.
  List<String> get labels => _labels;

  final Future<TensorRunner> Function() _openRunner;
  Future<TensorRunner>? _runner;

  /// Opens the runner once and shares that open across concurrent callers.
  /// A failed open is never cached: it clears [_runner] before the error
  /// reaches the caller, so the next call (a retried `score`, or another
  /// `warmUp`) tries again instead of rethrowing the same failure forever
  /// (Task 4 fix round 1, item 3).
  Future<TensorRunner> _openOrReuseRunner() {
    return _runner ??= _openRunner().catchError((Object error, StackTrace st) {
      _runner = null;
      Error.throwWithStackTrace(error, st);
    });
  }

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
