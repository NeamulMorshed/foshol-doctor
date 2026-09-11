import '../ids.dart';

// Who answered first run (flows §2, step 0.2). A helper never becomes a farmer record:
// the profile is the farmer being helped.
enum ProfileRole {
  farmer('farmer'),
  helper('helper');

  const ProfileRole(this.wire);

  final String wire;

  static ProfileRole fromWire(String wire) => values.firstWhere(
    (role) => role.wire == wire,
    orElse: () => throw FormatException('unknown profile role: $wire'),
  );
}

// A farmer on this device. Union-level location only (PRD §20); no name until Phase 3.
final class FarmerProfile {
  const FarmerProfile({
    required this.id,
    required this.enteredBy,
    required this.language,
    required this.unionId,
    required this.cropId,
  });

  final ProfileId id;
  final ProfileRole enteredBy;
  final String language;
  final String unionId;
  final String cropId;

  @override
  bool operator ==(Object other) =>
      other is FarmerProfile &&
      other.id == id &&
      other.enteredBy == enteredBy &&
      other.language == language &&
      other.unionId == unionId &&
      other.cropId == cropId;

  @override
  int get hashCode => Object.hash(id, enteredBy, language, unionId, cropId);
}

// A field, made silently at the first diagnosis (flows §12). Its name and size come
// later, one question at a time (Phase 3).
final class FieldRecord {
  const FieldRecord({
    required this.id,
    required this.profileId,
    required this.cropId,
    required this.unionId,
  });

  final FieldId id;
  final ProfileId profileId;
  final String cropId;
  final String unionId;

  @override
  bool operator ==(Object other) =>
      other is FieldRecord &&
      other.id == id &&
      other.profileId == profileId &&
      other.cropId == cropId &&
      other.unionId == unionId;

  @override
  int get hashCode => Object.hash(id, profileId, cropId, unionId);
}
