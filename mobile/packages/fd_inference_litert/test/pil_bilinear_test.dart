import 'dart:io';
import 'dart:typed_data';

import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter_test/flutter_test.dart';

// Deterministic RGB source, used for both the golden cases below:
//   R(x, y) = (x*7 + y*3) % 256
//   G(x, y) = (x*2 + y*5) % 256
//   B(x, y) = (x*11 + 256 - (y*4) % 256) % 256
RgbImage _formulaImage(int width, int height) {
  final rgb = Uint8List(width * height * 3);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final i = (y * width + x) * 3;
      rgb[i] = (x * 7 + y * 3) % 256;
      rgb[i + 1] = (x * 2 + y * 5) % 256;
      rgb[i + 2] = (x * 11 + 256 - (y * 4) % 256) % 256;
    }
  }
  return RgbImage(width: width, height: height, rgb: rgb);
}

Future<void> _expectMatchesGolden(int width, int height) async {
  final src = _formulaImage(width, height);
  final result = pilBilinearResize(src, width: 224, height: 224);

  expect(result.width, 224);
  expect(result.height, 224);

  final golden = await File(
    'test/fixtures/resize/golden-${width}x$height.rgb',
  ).readAsBytes();
  expect(golden.length, result.rgb.length);

  var maxDiff = 0;
  for (var i = 0; i < golden.length; i++) {
    final diff = (result.rgb[i] - golden[i]).abs();
    if (diff > maxDiff) maxDiff = diff;
  }
  expect(
    maxDiff,
    lessThanOrEqualTo(1),
    reason: 'max |difference| vs PIL BILINEAR should be <= 1 per channel',
  );
}

void main() {
  test('a 6x4 image shrunk to 3x2 matches the hand-worked values', () {
    final src = RgbImage(
      width: 6,
      height: 4,
      rgb: Uint8List.fromList([
        0,
        3,
        6,
        9,
        12,
        15,
        18,
        21,
        24,
        27,
        30,
        33,
        36,
        39,
        42,
        45,
        48,
        51,
        54,
        57,
        60,
        63,
        66,
        69,
        72,
        75,
        78,
        81,
        84,
        87,
        90,
        93,
        96,
        99,
        102,
        105,
        108,
        111,
        114,
        117,
        120,
        123,
        126,
        129,
        132,
        135,
        138,
        141,
        144,
        147,
        150,
        153,
        156,
        159,
        162,
        165,
        168,
        171,
        174,
        177,
        180,
        183,
        186,
        189,
        192,
        195,
        198,
        201,
        204,
        207,
        210,
        213,
      ]),
    );

    final result = pilBilinearResize(src, width: 3, height: 2);

    expect(result.width, 3);
    expect(result.height, 2);
    expect(
      result.rgb,
      Uint8List.fromList([
        45, 48, 51, 61, 65, 67, 78, 81, 84, //
        129, 132, 135, 145, 149, 151, 162, 165, 168,
      ]),
    );
  });

  test('a 2x2 image enlarged to 3x3 matches the hand-worked values', () {
    final src = RgbImage(
      width: 2,
      height: 2,
      rgb: Uint8List.fromList([
        10, 20, 30, 200, 150, 100, //
        0, 0, 0, 255, 255, 255,
      ]),
    );

    final result = pilBilinearResize(src, width: 3, height: 3);

    expect(result.width, 3);
    expect(result.height, 3);
    expect(
      result.rgb,
      Uint8List.fromList([
        10, 20, 30, 105, 85, 65, 200, 150, 100, //
        5, 10, 15, 116, 106, 96, 228, 202, 178, //
        0, 0, 0, 128, 128, 128, 255, 255, 255,
      ]),
    );
  });

  // Both hand-worked cases above were cross-checked (not just hand-derived)
  // against PIL and against this exact separable-triangle-filter algorithm
  // (aa8/_aa_axis in .worktrees/_ml-spike/resize_drift.py), reimplemented
  // here in Dart, using the mlenv scratch interpreter:
  //
  //   import numpy as np
  //   from resize_drift import aa8
  //   a1 = (np.arange(6*4*3).reshape(4, 6, 3) * 3 % 256).astype(np.uint8)
  //   print(list(aa8(a1, 3, 2).flatten()))
  //   a2 = np.array([[[10,20,30],[200,150,100]],
  //                  [[0,0,0],[255,255,255]]], dtype=np.uint8)
  //   print(list(aa8(a2, 3, 3).flatten()))
  //
  // aa8 itself was separately measured within 1 pixel level of real PIL
  // (resize_drift.py's docstring); the two golden-file cases below check
  // that directly against real PIL output.

  test(
    '320x240 formula image resized to 224x224 matches PIL BILINEAR '
    'within 1 per channel',
    () => _expectMatchesGolden(320, 240),
  );

  test(
    '240x320 formula image resized to 224x224 matches PIL BILINEAR '
    'within 1 per channel',
    () => _expectMatchesGolden(240, 320),
  );
}

// The two golden files above (test/fixtures/resize/golden-{w}x{h}.rgb) are
// raw, headerless 224x224x3 RGB bytes. Regenerate them with the mlenv
// scratch interpreter:
//
//   import numpy as np
//   from PIL import Image
//
//   def make_source(w, h):
//       x = np.arange(w).reshape(1, w)
//       y = np.arange(h).reshape(h, 1)
//       r = np.broadcast_to((x * 7 + y * 3) % 256, (h, w))
//       g = np.broadcast_to((x * 2 + y * 5) % 256, (h, w))
//       b = np.broadcast_to((x * 11 + 256 - (y * 4) % 256) % 256, (h, w))
//       return np.stack([r, g, b], axis=-1).astype(np.uint8)
//
//   for w, h in [(320, 240), (240, 320)]:
//       arr = make_source(w, h)
//       out = Image.fromarray(arr, mode="RGB").resize((224, 224), Image.BILINEAR)
//       with open(f"test/fixtures/resize/golden-{w}x{h}.rgb", "wb") as f:
//           f.write(np.asarray(out).tobytes())
