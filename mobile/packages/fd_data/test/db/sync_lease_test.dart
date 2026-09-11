import 'dart:io';

import 'package:fd_data/fd_data.dart';
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late File file;
  late FasolDatabase dbA;
  late FasolDatabase dbB;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fd_sync_lease');
    file = File('${dir.path}/fasol.sqlite');
    dbA = FasolDatabase.file(file);
    // Force the schema to exist before a second connection opens the same file.
    await dbA.customSelect('SELECT 1').getSingle();
    dbB = FasolDatabase.file(file);
  });

  tearDown(() async {
    await dbA.close();
    await dbB.close();
    await dir.delete(recursive: true);
  });

  test('A acquires, then B is refused', () async {
    final leaseA = SyncLease(dbA);
    final leaseB = SyncLease(dbB);

    expect(await leaseA.acquire('a'), isTrue);
    expect(await leaseB.acquire('b'), isFalse);
  });

  test('A releases, then B acquires', () async {
    final leaseA = SyncLease(dbA);
    final leaseB = SyncLease(dbB);

    expect(await leaseA.acquire('a'), isTrue);
    await leaseA.release('a');

    expect(await leaseB.acquire('b'), isTrue);
  });

  test('an expired lease is taken over', () async {
    var time = DateTime.utc(2026, 9, 28, 8);
    final leaseA = SyncLease(dbA, now: () => time);
    final leaseB = SyncLease(dbB, now: () => time);

    expect(await leaseA.acquire('a'), isTrue);
    time = time.add(SyncLease.ttl + const Duration(seconds: 1));

    expect(await leaseB.acquire('b'), isTrue);
  });

  test("a holder can't release a lease it doesn't own", () async {
    final leaseA = SyncLease(dbA);
    final leaseB = SyncLease(dbB);

    expect(await leaseA.acquire('a'), isTrue);
    await leaseB.release('b');

    // A's lease is unexpired and untouched: a third holder still can't take it.
    expect(await leaseB.acquire('c'), isFalse);
  });
}
