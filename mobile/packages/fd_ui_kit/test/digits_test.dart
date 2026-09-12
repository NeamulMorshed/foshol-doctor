import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('writes numbers in Bangla digits', () {
    expect(banglaDigits(0), '০');
    expect(banglaDigits(1203), '১২০৩');
  });

  test('writes a phone number in Bangla digits, keeping its leading zero', () {
    expect(banglaNumerals('16123'), '১৬১২৩');
    expect(banglaNumerals('01712'), '০১৭১২');
    expect(banglaNumerals('+880'), '+৮৮০');
  });
}
