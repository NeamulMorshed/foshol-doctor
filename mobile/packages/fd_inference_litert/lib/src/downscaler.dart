import 'dart:io';

import 'package:image/image.dart' as img;

import 'pil_bilinear.dart';
import 'rgb_image.dart';

/// Decodes a JPEG photo, applies its EXIF orientation, and stretches it to
/// `size x size` — the fixed shape the rice model's input tensor expects —
/// with [pilBilinearResize] (amendment-05 M8's parity bar needs PIL-exact
/// resampling, not plain point-sampled bilinear).
abstract interface class Downscaler {
  Future<RgbImage> load(String jpegPath, {required int size});
}

/// Pure-Dart [Downscaler]: decodes and bakes orientation with
/// `package:image` alone. Slower than [NativeDownscaler] on large camera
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
    final rgbImage = RgbImage(
      width: oriented.width,
      height: oriented.height,
      rgb: oriented.getBytes(order: img.ChannelOrder.rgb),
    );
    return pilBilinearResize(rgbImage, width: size, height: size);
  }
}
