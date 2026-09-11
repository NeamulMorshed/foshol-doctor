import 'dart:typed_data';

final class LumaPlane {
  LumaPlane({
    required this.bytes,
    required this.width,
    required this.height,
    required this.rowStride,
  }) {
    if (rowStride < width || bytes.length < rowStride * (height - 1) + width) {
      throw ArgumentError(
        'plane buffer is smaller than width, height and rowStride imply',
      );
    }
  }

  final Uint8List bytes;
  final int width;
  final int height;
  final int rowStride;

  int at(int x, int y) => bytes[y * rowStride + x];
}

final class FrameQuality {
  const FrameQuality({
    required this.sharpness,
    required this.meanLuma,
    required this.glareFraction,
  });

  /// Variance of the 4-neighbour Laplacian on the sampled grid.
  final double sharpness;

  /// 0–255.
  final double meanLuma;

  /// Share of sampled pixels at or above 250.
  final double glareFraction;

  static FrameQuality measure(LumaPlane plane, {int step = 2}) {
    if (step <= 0) {
      throw ArgumentError.value(step, 'step', 'must be > 0');
    }
    var lapCount = 0;
    var lapSum = 0.0;
    var lapSumSq = 0.0;
    for (var y = step; y < plane.height - step; y += step) {
      for (var x = step; x < plane.width - step; x += step) {
        final laplacian =
            plane.at(x - step, y) +
            plane.at(x + step, y) +
            plane.at(x, y - step) +
            plane.at(x, y + step) -
            4 * plane.at(x, y);
        lapSum += laplacian;
        lapSumSq += laplacian * laplacian;
        lapCount++;
      }
    }

    var samples = 0;
    var lumaSum = 0;
    var glare = 0;
    for (var y = 0; y < plane.height; y += step) {
      for (var x = 0; x < plane.width; x += step) {
        final value = plane.at(x, y);
        lumaSum += value;
        if (value >= 250) glare++;
        samples++;
      }
    }

    final lapMean = lapCount == 0 ? 0.0 : lapSum / lapCount;
    return FrameQuality(
      sharpness: lapCount == 0 ? 0 : lapSumSq / lapCount - lapMean * lapMean,
      meanLuma: samples == 0 ? 0 : lumaSum / samples,
      glareFraction: samples == 0 ? 0 : glare / samples,
    );
  }
}
