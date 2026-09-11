import 'package:drift/drift.dart';
import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';

import 'fasol_database.dart';

// Device-local profiles and fields (decision P1b-9). The active profile's id lives in
// meta, so switching profile (Phase 3) is one row.
final class DriftProfileStore implements ProfileStore {
  DriftProfileStore(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final FasolDatabase _db;
  final DateTime Function() _now;

  @override
  Future<FarmerProfile?> activeProfile() async {
    final row = await _db
        .customSelect(
          'SELECT p.profile_id, p.entered_by, p.language, p.union_id, p.crop_id '
          "FROM meta m JOIN profiles p ON p.profile_id = m.value WHERE m.key = 'active_profile'",
        )
        .getSingleOrNull();
    if (row == null) return null;
    return FarmerProfile(
      id: ProfileId(row.read<String>('profile_id')),
      enteredBy: ProfileRole.fromWire(row.read<String>('entered_by')),
      language: row.read<String>('language'),
      unionId: row.read<String>('union_id'),
      cropId: row.read<String>('crop_id'),
    );
  }

  @override
  Future<void> saveActive(FarmerProfile profile) => _db.transaction(() async {
    await _db.customStatement(
      'INSERT INTO profiles (profile_id, entered_by, language, union_id, crop_id, created_at) '
      'VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (profile_id) DO UPDATE SET '
      'entered_by = excluded.entered_by, language = excluded.language, '
      'union_id = excluded.union_id, crop_id = excluded.crop_id',
      [
        profile.id,
        profile.enteredBy.wire,
        profile.language,
        profile.unionId,
        profile.cropId,
        _now().millisecondsSinceEpoch,
      ],
    );
    await _db.customStatement(
      "INSERT INTO meta (key, value) VALUES ('active_profile', ?) "
      'ON CONFLICT (key) DO UPDATE SET value = excluded.value',
      [profile.id],
    );
  });

  @override
  Future<FieldRecord?> firstField(ProfileId profileId) async {
    final row = await _db
        .customSelect(
          'SELECT field_id, crop_id, union_id FROM fields WHERE profile_id = ? '
          'ORDER BY created_at, rowid LIMIT 1',
          variables: [Variable.withString(profileId)],
        )
        .getSingleOrNull();
    if (row == null) return null;
    return FieldRecord(
      id: FieldId(row.read<String>('field_id')),
      profileId: profileId,
      cropId: row.read<String>('crop_id'),
      unionId: row.read<String>('union_id'),
    );
  }

  @override
  Future<void> saveField(FieldRecord field) => _db.customStatement(
    'INSERT INTO fields (field_id, profile_id, crop_id, union_id, created_at) '
    'VALUES (?, ?, ?, ?, ?)',
    [
      field.id,
      field.profileId,
      field.cropId,
      field.unionId,
      _now().millisecondsSinceEpoch,
    ],
  );
}
