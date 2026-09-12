import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

import 'downscaler.dart';
import 'rgb_image.dart';

/// Platform [Downscaler]: uses `flutter_image_compress` to decode and
/// downscale a camera photo natively — orientation applied
/// (`autoCorrectionAngle: true`) — to a small *lossless* PNG intermediate at
/// least `size` on its shorter side. `package:image` then does the exact
/// `size x size` bilinear stretch the model's input tensor needs.
///
/// The native step avoids running `package:image`'s pure-Dart JPEG decoder
/// on a full-resolution camera photo, which is slow. It needs a platform
/// channel, so it cannot be exercised on the host — see this package's
/// README for how it's checked instead (on-device, Task 5).
final class NativeDownscaler implements Downscaler {
  const NativeDownscaler();

  @override
  Future<RgbImage> load(String jpegPath, {required int size}) async {
    final png = await FlutterImageCompress.compressWithFile(
      jpegPath,
      minWidth: size,
      minHeight: size,
      quality: 100,
      autoCorrectionAngle: true,
      format: CompressFormat.png,
    );
    if (png == null) {
      throw StateError('flutter_image_compress returned no data for $jpegPath');
    }
    final decoded = img.decodePng(png);
    if (decoded == null) {
      throw FormatException(
        'flutter_image_compress produced an undecodable PNG for $jpegPath',
      );
    }
    final resized = img.copyResize(
      decoded,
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
