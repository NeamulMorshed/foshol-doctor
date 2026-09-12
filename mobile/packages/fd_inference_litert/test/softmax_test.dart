import 'dart:math' as math;

import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sums to 1 within 1e-9', () {
    final probs = softmax([2.0, 1.0, 0.1, -3.0]);
    final sum = probs.fold<double>(0, (a, b) => a + b);
    expect((sum - 1.0).abs(), lessThan(1e-9));
  });

  test('large, close logits do not overflow (max-subtracted)', () {
    final probs = softmax([1000.0, 999.0]);

    expect(probs.every((p) => p.isFinite), isTrue);
    final sum = probs.fold<double>(0, (a, b) => a + b);
    expect((sum - 1.0).abs(), lessThan(1e-9));

    // exp(1000-1000)/(exp(0)+exp(-1)) and exp(-1)/(exp(0)+exp(-1))
    final denom = 1 + math.exp(-1.0);
    expect(probs[0], closeTo(1 / denom, 1e-9));
    expect(probs[1], closeTo(math.exp(-1.0) / denom, 1e-9));
  });

  test('keeps the input order', () {
    final probs = softmax([0.0, 5.0, -5.0]);
    expect(probs[1], greaterThan(probs[0]));
    expect(probs[0], greaterThan(probs[2]));
  });
}
