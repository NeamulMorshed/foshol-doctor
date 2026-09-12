import 'dart:math' as math;

/// Max-subtracted softmax: numerically stable for large logits, preserves
/// input order, and sums to 1.
List<double> softmax(List<double> logits) {
  if (logits.isEmpty) return const [];
  var maxLogit = logits[0];
  for (final logit in logits) {
    if (logit > maxLogit) maxLogit = logit;
  }
  final exps = [for (final logit in logits) math.exp(logit - maxLogit)];
  final sum = exps.fold<double>(0, (a, b) => a + b);
  return [for (final exp in exps) exp / sum];
}
