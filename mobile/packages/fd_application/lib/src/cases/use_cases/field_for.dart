import 'package:fd_domain/fd_domain.dart';

import '../../profiles/ports/profile_store.dart';
import '../../shared/ports/id_generator.dart';

// The profile's field, made silently at its first case (flows §12).
Future<FieldRecord> fieldFor(
  ProfileStore profiles,
  IdGenerator ids,
  FarmerProfile profile,
) async {
  final existing = await profiles.firstField(profile.id);
  if (existing != null) return existing;
  final field = FieldRecord(
    id: ids.newFieldId(),
    profileId: profile.id,
    cropId: profile.cropId,
    unionId: profile.unionId,
  );
  await profiles.saveField(field);
  return field;
}
