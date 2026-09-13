import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('the urgency follows the share of plants affected', () {
    final table = {
      (3, 0): Urgency.notSpreading,
      (3, 1): Urgency.somePlants,
      (3, 2): Urgency.spreading,
      (4, 1): Urgency.somePlants,
      (4, 2): Urgency.spreading,
      (4, 4): Urgency.spreading,
    };
    for (final MapEntry(key: (checked, affected), value: urgency)
        in table.entries) {
      expect(
        Incidence(checked: checked, affected: affected).urgency,
        urgency,
        reason: '$affected of $checked',
      );
    }
  });

  test('skipping never blocks: the urgency is "monitor"', () {
    const skipped = Incidence.skipped();
    expect(skipped.skipped, isTrue);
    expect(skipped.urgency, Urgency.monitor);
  });

  test('3 or 4 plants, and never more affected than checked', () {
    expect(() => Incidence(checked: 2, affected: 1), throwsArgumentError);
    expect(() => Incidence(checked: 5, affected: 1), throwsArgumentError);
    expect(() => Incidence(checked: 3, affected: 4), throwsArgumentError);
  });
}
