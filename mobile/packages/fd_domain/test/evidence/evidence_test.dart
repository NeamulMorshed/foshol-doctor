import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('evidence types round-trip through their wire names', () {
    for (final type in EvidenceType.values) {
      expect(EvidenceType.fromWire(type.wire), type);
    }
  });

  test('an unknown evidence type is a format error', () {
    expect(() => EvidenceType.fromWire('selfie'), throwsFormatException);
  });

  test('ModelScores.fromJson accepts integer scores', () {
    final scores = ModelScores.fromJson({
      'scores': {'healthy': 1, 'not_rice_leaf': 0},
      'observed_signs': ['yellowing'],
    }, modelVersion: 'placeholder-0.1.0');
    expect(scores.scores, {'healthy': 1.0, 'not_rice_leaf': 0.0});
    expect(scores.observedSigns, ['yellowing']);
    expect(scores.modelVersion, 'placeholder-0.1.0');
  });
}
