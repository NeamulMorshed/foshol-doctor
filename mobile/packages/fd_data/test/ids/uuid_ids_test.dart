import 'package:fd_data/fd_data.dart';
import 'package:test/test.dart';

final _v7 = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  test('every id is a fresh UUIDv7', () {
    final ids = UuidV7Ids();
    final all = <String>[
      ids.newEventId(),
      ids.newCaseId(),
      ids.newProfileId(),
      ids.newFieldId(),
    ];

    expect(all.every(_v7.hasMatch), isTrue, reason: '$all');
    expect(all.toSet(), hasLength(4));
  });

  test('the system clock is in UTC', () {
    expect(const SystemClock().now().isUtc, isTrue);
  });
}
