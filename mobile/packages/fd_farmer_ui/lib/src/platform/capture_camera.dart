import 'dart:typed_data';

import 'package:flutter/widgets.dart';

final class LumaFrame {
  const LumaFrame({
    required this.bytes,
    required this.width,
    required this.height,
    required this.rowStride,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final int rowStride;
}

enum CameraStart { started, denied, unavailable }

// The camera behind guided capture. farmer_app binds the camera plugin (P1b-14).
abstract interface class CaptureCamera {
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame);

  Widget preview();

  // Stops the frame stream, takes a still, and returns its path.
  Future<String> takePicture();

  Future<void> stop();
}
