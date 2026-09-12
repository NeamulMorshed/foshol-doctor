import 'dart:typed_data';

import 'rgb_image.dart';

// ImageNet normalization constants (R, G, B), matching the ONNX -> TFLite
// conversion pipeline (ml/src/fasol_ml/reference.py).
const _mean = [0.485, 0.456, 0.406];
const _std = [0.229, 0.224, 0.225];

/// Builds the model's NHWC float32 input tensor from a decoded image:
/// `(pixel / 255 - mean) / std`, per channel, in row-major order.
///
/// Since [image] already holds one image (an implicit batch of 1), its
/// row-major RGB byte layout is already the NHWC element order.
Float32List nhwcTensor(RgbImage image) {
  final pixelCount = image.width * image.height;
  final tensor = Float32List(pixelCount * 3);
  for (var i = 0; i < pixelCount; i++) {
    final base = i * 3;
    for (var c = 0; c < 3; c++) {
      tensor[base + c] = (image.rgb[base + c] / 255 - _mean[c]) / _std[c];
    }
  }
  return tensor;
}
