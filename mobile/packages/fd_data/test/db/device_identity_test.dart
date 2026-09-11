import 'package:fd_data/fd_data.dart';
import 'package:test/test.dart';

void main() {
  test('made once, then kept', () async {
    final db = FasolDatabase.memory();
    addTearDown(db.close);

    final first = await DeviceIdentity.load(db);
    final again = await DeviceIdentity.load(db);

    expect(again, first);
    expect(first, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-7')));
  });

  test('each install gets its own', () async {
    final a = FasolDatabase.memory();
    final b = FasolDatabase.memory();
    addTearDown(a.close);
    addTearDown(b.close);

    expect(await DeviceIdentity.load(a), isNot(await DeviceIdentity.load(b)));
  });
}
