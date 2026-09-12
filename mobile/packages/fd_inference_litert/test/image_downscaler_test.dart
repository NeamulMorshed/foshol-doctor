import 'dart:io';

import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('a 640x480 JPEG with EXIF orientation 6 comes back 224x224, with the '
      "colour that was at the image's top-left now at the top-right", () async {
    const width = 640;
    const height = 480;
    const markerSize = 80;

    final source = img.Image(width: width, height: height, numChannels: 3);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        source.setPixelRgb(x, y, 0, 0, 255); // background: blue
      }
    }
    for (var y = 0; y < markerSize; y++) {
      for (var x = 0; x < markerSize; x++) {
        source.setPixelRgb(x, y, 255, 0, 0); // top-left marker: red
      }
    }
    source.exif.imageIfd.orientation = 6;

    final tempDir = await Directory.systemTemp.createTemp(
      'fd_inference_litert_test_',
    );
    addTearDown(() => tempDir.delete(recursive: true));
    final jpegFile = File('${tempDir.path}/oriented.jpg');
    await jpegFile.writeAsBytes(img.encodeJpg(source, quality: 95));

    final result = await const ImageDownscaler().load(jpegFile.path, size: 224);

    expect(result.width, 224);
    expect(result.height, 224);
    expect(result.rgb.length, 224 * 224 * 3);

    (int, int, int) pixelAt(int x, int y) {
      final i = (y * result.width + x) * 3;
      return (result.rgb[i], result.rgb[i + 1], result.rgb[i + 2]);
    }

    final (topLeftR, _, topLeftB) = pixelAt(0, 0);
    final (topRightR, _, topRightB) = pixelAt(result.width - 1, 0);

    // Baking orientation 6 rotates the stored image 90 degrees; the red
    // marker that was at the stored top-left ends up at the top-right of
    // the correctly-oriented, then downscaled, result.
    expect(
      topRightR,
      greaterThan(topRightB),
      reason: 'top-right should now be red',
    );
    expect(
      topLeftB,
      greaterThan(topLeftR),
      reason: 'top-left should still be background blue',
    );
  });
}
