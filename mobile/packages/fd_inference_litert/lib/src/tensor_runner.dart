import 'dart:typed_data';

/// Runs a single-input, single-output float32 model.
abstract interface class TensorRunner {
  Future<List<double>> run(Float32List input);
  Future<void> close();
}
