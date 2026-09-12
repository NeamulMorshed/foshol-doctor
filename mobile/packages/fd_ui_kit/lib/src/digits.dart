const _bangla = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

String banglaDigits(int n) => banglaNumerals(n.toString());

// A number as written, such as a phone number with a leading zero, in Bangla digits.
// Anything that isn't a digit stays as it is.
String banglaNumerals(String s) => [
  for (final unit in s.codeUnits)
    unit >= 0x30 && unit <= 0x39
        ? _bangla[unit - 0x30]
        : String.fromCharCode(unit),
].join();
