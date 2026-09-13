import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('the Dhaka date turns over at 18:00 UTC', () {
    expect(
      dhakaDate(DateTime.utc(2026, 10, 7, 17, 59)),
      DateTime.utc(2026, 10, 7),
    );
    expect(dhakaDate(DateTime.utc(2026, 10, 7, 18)), DateTime.utc(2026, 10, 8));
  });

  test('a local time is converted before taking the date', () {
    final instant = DateTime.utc(2026, 10, 7, 20);
    expect(dhakaDate(instant.toLocal()), DateTime.utc(2026, 10, 8));
  });

  test('dates travel as YYYY-MM-DD', () {
    expect(dateWire(DateTime.utc(2026, 1, 5)), '2026-01-05');
    expect(dateFromWire('2026-10-08'), DateTime.utc(2026, 10, 8));
    expect(() => dateFromWire('8 Oct 2026'), throwsFormatException);
  });
}
