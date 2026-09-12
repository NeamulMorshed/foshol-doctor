import 'dart:typed_data';

import 'rgb_image.dart';

const _channels = 3;

/// PIL-exact `Image.BILINEAR` resize: a separable, antialiasing triangle
/// filter. This resize alone matches `ml/src/fasol_ml/reference.py`'s PIL
/// `Image.BILINEAR` within 1 pixel level (see `test/pil_bilinear_test.dart`)
/// — plain point-sampled bilinear (`package:image`'s `Interpolation.linear`)
/// does not antialias on shrink and was measured off by up to 0.49. This
/// resize is not, by itself, what keeps end-to-end probabilities within
/// amendment-05 M8's 0.02 parity bar: that also depends on the JPEG
/// decoder, which this function never touches (see the package README's
/// "What Step 4 found").
///
/// Per axis: `scale = in / out`, `support = max(scale, 1.0)` (widened on
/// shrink so every source pixel under an output pixel contributes), sample
/// centre `c = (i + 0.5) * scale`, source taps from `floor(c - support)` to
/// `ceil(c + support)` (clamped to the image), weight
/// `max(0, 1 - |(x + 0.5 - c) / support|)`, normalised to sum to 1 per
/// output pixel. The horizontal pass runs first, is rounded and clipped to
/// 8 bits, then the vertical pass runs on that, then rounds and clips
/// again. A pass whose size doesn't change is skipped.
///
/// This is a direct port of `aa8`/`_aa_axis` in
/// `.worktrees/_ml-spike/resize_drift.py`, which measured this algorithm
/// against real PIL: max |pixel difference| = 1, max ONNX probability
/// difference = 0.0056, across 12 images (3 synthetic fixtures + 9 photos
/// up to 960px).
RgbImage pilBilinearResize(
  RgbImage src, {
  required int width,
  required int height,
}) {
  var data = Float64List(src.width * src.height * _channels);
  for (var i = 0; i < data.length; i++) {
    data[i] = src.rgb[i].toDouble();
  }
  var w = src.width;
  var h = src.height;

  if (width != w) {
    data = _roundClip(
      _resizeAxis(data, inW: w, inH: h, outSize: width, horizontal: true),
    );
    w = width;
  }
  if (height != h) {
    data = _roundClip(
      _resizeAxis(data, inW: w, inH: h, outSize: height, horizontal: false),
    );
    h = height;
  }

  final rgb = Uint8List(w * h * _channels);
  for (var i = 0; i < rgb.length; i++) {
    rgb[i] = data[i].toInt();
  }
  return RgbImage(width: w, height: h, rgb: rgb);
}

// Per-output-index source taps and their normalised weights along one axis.
final class _Taps {
  _Taps(this.indices, this.weights);
  final List<int> indices;
  final List<double> weights;
}

List<_Taps> _computeTaps({required int inSize, required int outSize}) {
  final scale = inSize / outSize;
  final support = scale > 1.0 ? scale : 1.0;
  return [
    for (var i = 0; i < outSize; i++) _tapsFor(i, scale, support, inSize),
  ];
}

_Taps _tapsFor(int i, double scale, double support, int inSize) {
  final centre = (i + 0.5) * scale;
  var lo = (centre - support).floor();
  if (lo < 0) lo = 0;
  var hi = (centre + support).ceil();
  if (hi > inSize) hi = inSize;

  final indices = <int>[];
  final weights = <double>[];
  var sum = 0.0;
  for (var x = lo; x < hi; x++) {
    final d = (x + 0.5 - centre) / support;
    final weight = 1.0 - (d < 0 ? -d : d);
    final clamped = weight > 0.0 ? weight : 0.0;
    indices.add(x);
    weights.add(clamped);
    sum += clamped;
  }
  for (var k = 0; k < weights.length; k++) {
    weights[k] /= sum;
  }
  return _Taps(indices, weights);
}

// Resizes one axis of an (inH, inW, 3) row-major float array. Horizontal
// resizes width (inW -> outSize, height unchanged); vertical resizes height
// (inH -> outSize, width unchanged).
Float64List _resizeAxis(
  Float64List data, {
  required int inW,
  required int inH,
  required int outSize,
  required bool horizontal,
}) {
  final taps = _computeTaps(inSize: horizontal ? inW : inH, outSize: outSize);

  if (horizontal) {
    final out = Float64List(inH * outSize * _channels);
    for (var y = 0; y < inH; y++) {
      for (var ox = 0; ox < outSize; ox++) {
        final t = taps[ox];
        for (var ch = 0; ch < _channels; ch++) {
          var acc = 0.0;
          for (var k = 0; k < t.indices.length; k++) {
            acc +=
                data[(y * inW + t.indices[k]) * _channels + ch] * t.weights[k];
          }
          out[(y * outSize + ox) * _channels + ch] = acc;
        }
      }
    }
    return out;
  }

  final out = Float64List(outSize * inW * _channels);
  for (var oy = 0; oy < outSize; oy++) {
    final t = taps[oy];
    for (var x = 0; x < inW; x++) {
      for (var ch = 0; ch < _channels; ch++) {
        var acc = 0.0;
        for (var k = 0; k < t.indices.length; k++) {
          acc += data[(t.indices[k] * inW + x) * _channels + ch] * t.weights[k];
        }
        out[(oy * inW + x) * _channels + ch] = acc;
      }
    }
  }
  return out;
}

Float64List _roundClip(Float64List data) {
  final out = Float64List(data.length);
  for (var i = 0; i < data.length; i++) {
    out[i] = _clip(_rint(data[i]));
  }
  return out;
}

double _clip(double v) {
  if (v < 0.0) return 0.0;
  if (v > 255.0) return 255.0;
  return v;
}

// Round-half-to-even, matching numpy's `rint` (and PIL's own rounding),
// so the tiny hand-checked cases in the test are bit-exact rather than
// merely close.
double _rint(double x) {
  final floor = x.floorToDouble();
  final diff = x - floor;
  if (diff < 0.5) return floor;
  if (diff > 0.5) return floor + 1;
  final floorIsEven = floor.toInt().isEven;
  return floorIsEven ? floor : floor + 1;
}
