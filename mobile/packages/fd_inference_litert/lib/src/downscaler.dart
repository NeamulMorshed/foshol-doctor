import 'dart:io';

import 'package:image/image.dart' as img;

import 'rgb_image.dart';

/// Decodes a JPEG photo, applies its EXIF orientation, and stretches it to
/// `size x size` — the fixed shape the rice model's input tensor expects.
abstract interface class Downscaler {
  Future<RgbImage> load(String jpegPath, {required int size});
}

/// Pure-Dart [Downscaler]: decodes, bakes orientation, and bilinear-stretches
/// with `package:image` alone. Slower than [NativeDownscaler] on large camera
/// photos but needs no platform channel, so it also runs on the host (used by
/// this package's tests).
final class ImageDownscaler implements Downscaler {
  const ImageDownscaler();

  @override
  Future<RgbImage> load(String jpegPath, {required int size}) async {
    final bytes = await File(jpegPath).readAsBytes();
    final decoded = img.decodeJpg(bytes);
    if (decoded == null) {
      throw FormatException('Not a decodable JPEG: $jpegPath');
    }
    final oriented = img.bakeOrientation(decoded);
    final resized = img.copyResize(
      oriented,
      width: size,
      height: size,
      interpolation: img.Interpolation.linear,
    );
    return RgbImage(
      width: size,
      height: size,
      rgb: resized.getBytes(order: img.ChannelOrder.rgb),
    );
  }
}
