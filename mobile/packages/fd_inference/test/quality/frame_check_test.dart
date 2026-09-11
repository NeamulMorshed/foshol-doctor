import 'dart:typed_data';

import 'package:fd_domain/fd_domain.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:test/test.dart';

const size = 64;

Uint8List flat(int luma) =>
    Uint8List(size * size)..fillRange(0, size * size, luma);

// Leaf-like texture: sharp, mid-grey on average, few saturated pixels (a glibc LCG).
Uint8List texture({int scaleTo = 255}) {
  var s = 12345;
  return Uint8List.fromList([
    for (var i = 0; i < size * size; i++)
      (((s = (s * 1103515245 + 12345) & 0x7fffffff) >> 16) & 0xff) *
          scaleTo ~/
          255,
  ]);
}

List<QualityProblem> check(Uint8List luma) => const LaplacianFrameCheck()
    .problems(luma: luma, width: size, height: size, rowStride: size);

void main() {
  test('a sharp, well-lit frame is usable', () {
    expect(check(texture()), isEmpty);
  });

  test('a flat frame is blurry', () {
    expect(check(flat(128)), [QualityProblem.blurry]);
  });

  test('darkness comes first: it is the one correction to speak', () {
    expect(check(flat(20)), [QualityProblem.tooDark, QualityProblem.blurry]);
  });

  test('a blown-out frame has glare', () {
    expect(check(flat(255)), [QualityProblem.glare, QualityProblem.blurry]);
  });

  test('a sharp but dark frame is only too dark', () {
    expect(check(texture(scaleTo: 40)), [QualityProblem.tooDark]);
  });
}
