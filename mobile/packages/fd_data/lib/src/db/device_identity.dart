import 'package:fd_domain/fd_domain.dart';
import 'package:uuid/uuid.dart';

import 'fasol_database.dart';

// This install's device id: a UUIDv7 made on first launch and kept in meta (decision
// P1b-20). Events carry it from the first offline write, before enrolment (plan §4.3).
abstract final class DeviceIdentity {
  static Future<DeviceId> load(FasolDatabase db) async {
    await db.customStatement(
      "INSERT INTO meta (key, value) VALUES ('device_id', ?) ON CONFLICT (key) DO NOTHING",
      [const Uuid().v7()],
    );
    final row = await db
        .customSelect("SELECT value FROM meta WHERE key = 'device_id'")
        .getSingle();
    return DeviceId(row.read<String>('value'));
  }
}
