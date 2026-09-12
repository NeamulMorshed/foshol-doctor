import 'dart:convert';

import 'package:farmer_app/bootstrap/sync_graph.dart';
import 'package:flutter_test/flutter_test.dart';

// SyncGraph itself builds real database, http and WorkManager plumbing in open(), so it
// has no seam for a unit test; decodePackPublicKey is the pure piece of Task 14 review
// finding 2 that can be tested without building the rest of the graph.
void main() {
  test('no key means no pack updates', () {
    expect(decodePackPublicKey(''), isNull);
  });

  test('a 32-byte key decodes', () {
    final key = List<int>.generate(32, (i) => i);

    expect(decodePackPublicKey(base64Encode(key)), key);
  });

  test('the wrong length disables pack updates, not sync', () {
    expect(decodePackPublicKey(base64Encode(List<int>.filled(16, 1))), isNull);
  });

  test('a value that is not base64 disables pack updates, not sync', () {
    expect(decodePackPublicKey('not valid base64 !!'), isNull);
  });
}
