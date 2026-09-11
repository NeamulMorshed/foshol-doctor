import 'dart:typed_data';

import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

LumaPlane plane(
  int width,
  int height,
  int Function(int x, int y) value, {
  int? rowStride,
}) {
  final stride = rowStride ?? width;
  final bytes = Uint8List(stride * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      bytes[y * stride + x] = value(x, y);
    }
  }
  return LumaPlane(
    bytes: bytes,
    width: width,
    height: height,
    rowStride: stride,
  );
}

void main() {
  test('a flat frame has zero sharpness', () {
    expect(FrameQuality.measure(plane(64, 48, (_, _) => 128)).sharpness, 0);
  });

  test('a high-contrast checkerboard is sharp', () {
    final checker = plane(
      64,
      48,
      (x, y) => ((x ~/ 2) + (y ~/ 2)).isEven ? 0 : 255,
    );
    expect(FrameQuality.measure(checker).sharpness, greaterThan(100000));
  });

  test('a saturated frame is all glare', () {
    final quality = FrameQuality.measure(plane(64, 48, (_, _) => 255));
    expect(quality.meanLuma, 255);
    expect(quality.glareFraction, 1);
  });

  test('a dark frame reads dark with no glare', () {
    final quality = FrameQuality.measure(plane(64, 48, (_, _) => 10));
    expect(quality.meanLuma, 10);
    expect(quality.glareFraction, 0);
  });

  test('row-stride padding is never sampled', () {
    expect(
      FrameQuality.measure(
        plane(64, 48, (_, _) => 128, rowStride: 80),
      ).sharpness,
      0,
    );
  });

  test('an undersized buffer is rejected', () {
    expect(
      () =>
          LumaPlane(bytes: Uint8List(10), width: 64, height: 48, rowStride: 64),
      throwsArgumentError,
    );
  });

  test('a zero step is rejected instead of looping forever', () {
    expect(
      () => FrameQuality.measure(plane(64, 48, (_, _) => 128), step: 0),
      throwsArgumentError,
    );
  });

  test('a negative step is rejected instead of indexing out of range', () {
    expect(
      () => FrameQuality.measure(plane(64, 48, (_, _) => 128), step: -1),
      throwsArgumentError,
    );
  });
}
