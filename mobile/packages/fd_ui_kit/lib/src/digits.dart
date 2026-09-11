const _bangla = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

String banglaDigits(int n) => [
  for (final unit in n.toString().codeUnits)
    unit >= 0x30 && unit <= 0x39
        ? _bangla[unit - 0x30]
        : String.fromCharCode(unit),
].join();
