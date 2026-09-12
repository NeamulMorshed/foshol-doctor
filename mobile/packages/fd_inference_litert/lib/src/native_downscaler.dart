import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;

import 'downscaler.dart';
import 'pil_bilinear.dart';
import 'rgb_image.dart';

// 4x the model's 224px input: big enough that the native step only ever
// shrinks (never enlarges past 224 before the final filter), small enough
// that pilBilinearResize's real antialiasing still has plenty of source
// pixels to average per output pixel.
const _nativeMinDimension = 896;

/// Platform [Downscaler]: uses `flutter_image_compress` to decode and
/// downscale a camera photo natively — orientation applied
/// (`autoCorrectionAngle: true`) — to a small *lossless* PNG intermediate at
/// least [_nativeMinDimension] on its shorter side, so big camera photos
/// shrink natively first. [pilBilinearResize] then does the exact
/// `size x size` PIL-exact stretch the model's input tensor needs — the real
/// antialiasing happens here, not in the native step.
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
      minWidth: _nativeMinDimension,
      minHeight: _nativeMinDimension,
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
    final rgbImage = RgbImage(
      width: decoded.width,
      height: decoded.height,
      rgb: decoded.getBytes(order: img.ChannelOrder.rgb),
    );
    return pilBilinearResize(rgbImage, width: size, height: size);
  }
}
