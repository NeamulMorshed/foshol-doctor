import 'dart:typed_data';

import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('produces NHWC float32 values with ImageNet mean/std normalization', () {
    // A 2x2 RGB image, row-major, no alpha:
    //   (0,0)=black   (1,0)=white
    //   (0,1)=red     (1,1)=custom (10, 20, 30)
    final image = RgbImage(
      width: 2,
      height: 2,
      rgb: Uint8List.fromList([
        0, 0, 0, // row 0, col 0: black
        255, 255, 255, // row 0, col 1: white
        255, 0, 0, // row 1, col 0: red
        10, 20, 30, // row 1, col 1: custom
      ]),
    );

    final tensor = nhwcTensor(image);

    const mean = [0.485, 0.456, 0.406];
    const std = [0.229, 0.224, 0.225];
    double expected(int value, int channel) =>
        (value / 255 - mean[channel]) / std[channel];

    expect(tensor, isA<Float32List>());
    expect(tensor.length, 2 * 2 * 3);

    final expectedValues = <double>[
      // (0,0) black
      expected(0, 0), expected(0, 1), expected(0, 2),
      // (0,1) white
      expected(255, 0), expected(255, 1), expected(255, 2),
      // (1,0) red
      expected(255, 0), expected(0, 1), expected(0, 2),
      // (1,1) custom
      expected(10, 0), expected(20, 1), expected(30, 2),
    ];

    expect(tensor.length, expectedValues.length);
    for (var i = 0; i < expectedValues.length; i++) {
      expect(tensor[i], closeTo(expectedValues[i], 1e-6), reason: 'index $i');
    }
  });
}
