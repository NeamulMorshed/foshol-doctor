import 'dart:typed_data';

import 'package:fd_domain/fd_domain.dart';

// The live check behind capture coaching (flows §5.2). fd_inference implements it.
abstract interface class FrameQualityCheck {
  // What's wrong with one camera frame's luma plane, worst first; empty when usable.
  List<QualityProblem> problems({
    required Uint8List luma,
    required int width,
    required int height,
    required int rowStride,
  });
}
