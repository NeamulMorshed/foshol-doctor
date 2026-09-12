import 'dart:typed_data';

/// A decoded image as row-major, interleaved RGB bytes (no alpha channel).
///
/// `rgb` has exactly `width * height * 3` bytes, laid out
/// `[r0, g0, b0, r1, g1, b1, ...]` reading left-to-right, top-to-bottom.
final class RgbImage {
  const RgbImage({
    required this.width,
    required this.height,
    required this.rgb,
  });

  final int width;
  final int height;
  final Uint8List rgb;
}
