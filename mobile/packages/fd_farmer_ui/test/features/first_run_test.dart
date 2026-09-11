import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

Future<void> tapText(WidgetTester tester, String key) async {
  await tester.tap(find.text(bn(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a new install starts at first run, not Home', (tester) async {
    await pumpApp(tester, firstRun: true);

    expect(location(tester), Routes.firstRun);
    expect(find.text(bn(UiKeys.firstRunRole)), findsOneWidget);
  });

  testWidgets('three taps reach the camera: role, union, allow', (
    tester,
  ) async {
    final profiles = InMemoryProfileStore();
    await pumpApp(tester, firstRun: true, profiles: profiles);

    await tapText(tester, UiKeys.firstRunRoleFarmer);
    await tapText(tester, 'loc.fixture_union_2');
    await tapText(tester, UiKeys.allow);

    expect(location(tester), Routes.capture);
    final profile = (await profiles.activeProfile())!;
    expect(
      (profile.enteredBy, profile.language, profile.unionId, profile.cropId),
      (ProfileRole.farmer, 'bn', 'fixture-union-2', 'rice'),
    );
  });

  testWidgets('a question with one answer is answered for the farmer', (
    tester,
  ) async {
    final voice = FakeVoice();
    await pumpApp(tester, firstRun: true, voice: voice);

    await tapText(tester, UiKeys.firstRunRoleFarmer);

    // One district and one upazila in the pack: straight to the union question.
    expect(find.text(bn(UiKeys.firstRunDistrict)), findsNothing);
    expect(find.text(bn(UiKeys.firstRunUnion)), findsOneWidget);
    expect(find.text(bn('loc.fixture_union_1')), findsOneWidget);
    expect(voice.said, [UiKeys.firstRunRole, UiKeys.firstRunUnion]);
  });

  testWidgets("a helper's profile is the farmer being helped", (tester) async {
    final profiles = InMemoryProfileStore();
    await pumpApp(tester, firstRun: true, profiles: profiles);

    await tapText(tester, UiKeys.firstRunRoleHelper);
    await tapText(tester, 'loc.fixture_union_1');

    expect((await profiles.activeProfile())!.enteredBy, ProfileRole.helper);
  });

  testWidgets('"not now" goes Home without the camera', (tester) async {
    await pumpApp(tester, firstRun: true);

    await tapText(tester, UiKeys.firstRunRoleFarmer);
    await tapText(tester, 'loc.fixture_union_1');
    await tapText(tester, UiKeys.notNow);

    expect(location(tester), Routes.home);
  });

  testWidgets('a stored profile skips first run', (tester) async {
    await pumpApp(tester);
    expect(location(tester), Routes.home);
  });
}
