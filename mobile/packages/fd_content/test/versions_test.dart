import 'package:fd_content/fd_content.dart';
import 'package:test/test.dart';

void main() {
  test('orders by major, then minor, then patch', () {
    expect(compareVersions('0.1.0', '0.1.0'), 0);
    expect(compareVersions('0.2.0', '0.10.0'), lessThan(0));
    expect(compareVersions('1.0.0', '0.9.9'), greaterThan(0));
  });

  test('refuses anything but major.minor.patch', () {
    expect(() => compareVersions('1.0', '1.0.0'), throwsFormatException);
  });
}
