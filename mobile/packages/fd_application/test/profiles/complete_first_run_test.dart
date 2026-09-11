import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:test/test.dart';

void main() {
  test('first run creates the farmer profile and makes it active', () async {
    final profiles = InMemoryProfileStore();
    final firstRun = CompleteFirstRun(profiles: profiles, ids: SequentialIds());

    final profile = await firstRun(
      role: ProfileRole.helper,
      language: 'bn',
      unionId: 'fixture-union-2',
      cropId: 'rice',
    );

    expect(await profiles.activeProfile(), profile);
    expect(profile.enteredBy, ProfileRole.helper);
    expect(profile.unionId, 'fixture-union-2');
  });
}
