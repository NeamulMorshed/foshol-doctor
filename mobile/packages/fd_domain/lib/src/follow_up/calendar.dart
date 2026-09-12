// The pilot is in Bangladesh: Asia/Dhaka is UTC+6 all year, with no daylight saving
// (phase-2b decision P2b-11). Dates are UTC midnights, compared as calendar days.
const dhakaOffset = Duration(hours: 6);

DateTime dhakaDate(DateTime instant) {
  final local = instant.toUtc().add(dhakaOffset);
  return DateTime.utc(local.year, local.month, local.day);
}

String dateWire(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

final _date = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

DateTime dateFromWire(String wire) {
  final match = _date.firstMatch(wire);
  if (match == null) throw FormatException('not a YYYY-MM-DD date: $wire');
  return DateTime.utc(
    int.parse(match[1]!),
    int.parse(match[2]!),
    int.parse(match[3]!),
  );
}
