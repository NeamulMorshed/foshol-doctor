import 'dart:convert';
import 'dart:io';

import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  final cases =
      (jsonDecode(
                File(
                  '../../../contracts/fixtures/v1/ordering/merge.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>)['cases']!
          as List<Object?>;

  for (final (index, raw) in cases.indexed) {
    test('contract ordering case $index', () {
      final c = raw! as Map<String, Object?>;
      final keys = [
        for (final e
            in (c['events']! as List<Object?>).cast<Map<String, Object?>>())
          EventOrderKey(
            eventId: e['event_id']! as String,
            serverSeq: e['server_seq'] as int?,
            deviceSeq: e['device_seq'] as int?,
          ),
      ];
      final ordered = orderForProjection(keys, (k) => k);
      expect([for (final k in ordered) k.eventId], c['expected_order']);
    });
  }

  test('an event with neither sequence number is rejected', () {
    expect(
      () => orderForProjection([const EventOrderKey(eventId: 'x')], (k) => k),
      throwsStateError,
    );
  });
}
