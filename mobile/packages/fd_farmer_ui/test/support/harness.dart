import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

final class FakeVoice implements Voice {
  final said = <String>[];

  @override
  Future<bool> say(SpokenLine line) async {
    said.add(line.key);
    return true;
  }

  @override
  Future<void> stop() async {}
}

final class FakeDialer implements Dialer {
  final dialled = <String>[];

  @override
  Future<void> dial(String number) async => dialled.add(number);
}

const testPackKeys = [
  'loc.fixture_district',
  'loc.fixture_upazila',
  'loc.fixture_union_1',
  'loc.fixture_union_2',
];

// Every line's text is "bn:<key>", so tests find copy without knowing Bangla.
PackCopy testCopy({
  List<String> extraKeys = const [],
  Map<String, ProblemCopy> problems = const {},
}) => PackCopy(
  contentVersion: 'fixture-rice@0.1.0',
  language: 'bn',
  callCentre: '16123',
  districts: [
    Place(
      id: 'fixture-district',
      nameKey: 'loc.fixture_district',
      children: [
        Place(
          id: 'fixture-upazila',
          nameKey: 'loc.fixture_upazila',
          children: [
            Place(id: 'fixture-union-1', nameKey: 'loc.fixture_union_1'),
            Place(id: 'fixture-union-2', nameKey: 'loc.fixture_union_2'),
          ],
        ),
      ],
    ),
  ],
  lines: {
    for (final key in [...UiKeys.all, ...testPackKeys, ...extraKeys])
      key: CopyLine(key: key, text: 'bn:$key'),
  },
  problems: problems,
);

const testProfile = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);

Future<void> pumpApp(
  WidgetTester tester, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
  bool firstRun = false,
  InMemoryProfileStore? profiles,
  SequentialIds? ids,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeCopyProvider.overrideWithValue(copy ?? testCopy()),
        voiceProvider.overrideWithValue(voice ?? FakeVoice()),
        dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
        profileStoreProvider.overrideWithValue(
          profiles ?? InMemoryProfileStore(),
        ),
        idGeneratorProvider.overrideWithValue(ids ?? SequentialIds()),
        initialProfileProvider.overrideWithValue(firstRun ? null : testProfile),
      ],
      child: const FasolApp(),
    ),
  );
  await tester.pumpAndSettle();
}

// go_router 17.5.0's `RouteMatchList.uri` deliberately excludes `ImperativeRouteMatch`
// entries (its own doc comment: "This uri only reflects RouteMatch that are not
// ImperativeRouteMatch"), so a `context.push` (Diagnose, from Home or the bar) never
// shows up in `.uri.path` — it would always read back as the branch left behind. Read
// the pushed route's own location when the top match is imperative, matching the
// drill-down go_router's own `GoRouteInformationParser.restoreRouteInformation` uses.
String location(WidgetTester tester) {
  final configuration = ProviderScope.containerOf(
    tester.element(find.byType(FasolApp)),
  ).read(routerProvider).routerDelegate.currentConfiguration;
  final last = configuration.matches.last;
  return last is ImperativeRouteMatch
      ? last.matchedLocation
      : configuration.uri.path;
}

String bn(String key) => 'bn:$key';
