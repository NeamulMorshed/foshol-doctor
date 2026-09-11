import 'package:fd_domain/fd_domain.dart';

import '../../shared/ports/id_generator.dart';
import '../ports/profile_store.dart';

// The end of first run: the profile exists and is active. No field yet; the first
// diagnosis makes one silently (flows §12).
final class CompleteFirstRun {
  const CompleteFirstRun({required this.profiles, required this.ids});

  final ProfileStore profiles;
  final IdGenerator ids;

  Future<FarmerProfile> call({
    required ProfileRole role,
    required String language,
    required String unionId,
    required String cropId,
  }) async {
    final profile = FarmerProfile(
      id: ids.newProfileId(),
      enteredBy: role,
      language: language,
      unionId: unionId,
      cropId: cropId,
    );
    await profiles.saveActive(profile);
    return profile;
  }
}
