import 'package:fd_domain/fd_domain.dart';

abstract interface class ProfileStore {
  // The farmer this device is working for; null before first run.
  Future<FarmerProfile?> activeProfile();

  // Saves the profile and makes it the active one.
  Future<void> saveActive(FarmerProfile profile);

  // The profile's first field, or null before its first diagnosis.
  Future<FieldRecord?> firstField(ProfileId profileId);

  Future<void> saveField(FieldRecord field);
}
