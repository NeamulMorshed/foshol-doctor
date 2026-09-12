import 'dart:typed_data';

import 'package:flutter_litert/flutter_litert.dart';

import 'tensor_runner.dart';

/// [TensorRunner] backed by `flutter_litert`, running on XNNPACK (CPU) via
/// an [IsolateInterpreter] so inference doesn't block the UI isolate.
///
/// Never enables NNAPI or a GPU/NPU delegate (plan §S1-2): XNNPACK only.
final class LiteRtRunner implements TensorRunner {
  LiteRtRunner._(this._interpreter, this._isolateInterpreter, this._outputSize);

  final Interpreter _interpreter;
  final IsolateInterpreter _isolateInterpreter;
  final int _outputSize;

  static Future<LiteRtRunner> fromBytes(
    Uint8List model, {
    int threads = 2,
  }) async {
    final options = InterpreterOptions()
      ..threads = threads
      ..addDelegate(
        XNNPackDelegate(options: XNNPackDelegateOptions(numThreads: threads)),
      );
    final interpreter = Interpreter.fromBuffer(model, options: options);
    final isolateInterpreter = await IsolateInterpreter.create(
      address: interpreter.address,
    );
    final outputShape = interpreter.getOutputTensor(0).shape;
    final outputSize = outputShape.fold(1, (a, b) => a * b);
    return LiteRtRunner._(interpreter, isolateInterpreter, outputSize);
  }

  @override
  Future<List<double>> run(Float32List input) async {
    final output = Float32List(_outputSize);
    // A raw Uint8List view of the same bytes: flutter_litert's tensor
    // machinery copies it into the input tensor with one memcpy, and
    // passing it as one flat, unboxed buffer means the isolate boundary
    // copies bytes rather than deep-copying 150,528 boxed doubles (plan's
    // <800ms warm latency budget).
    final bytes = input.buffer.asUint8List(
      input.offsetInBytes,
      input.lengthInBytes,
    );
    await _isolateInterpreter.run(bytes, output);
    return output;
  }

  @override
  Future<void> close() async {
    await _isolateInterpreter.close();
    _interpreter.close();
  }
}
