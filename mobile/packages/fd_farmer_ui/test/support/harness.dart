import 'dart:async';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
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

// A store whose read fails, as a real one occasionally does (F9): a screen built on
// it must show its empty state, never an uncaught error.
final class FailingCaseEventStore implements CaseEventStore {
  const FailingCaseEventStore();

  @override
  Future<List<CaseEvent>> eventsFor(CaseId caseId) =>
      throw UnimplementedError('not used by this fake');

  @override
  Future<List<CaseEvent>> append(List<EventDraft> drafts) =>
      throw UnimplementedError('not used by this fake');

  @override
  Future<List<CaseEvent>> eventsOfTypes(Set<CaseEventType> types) =>
      throw StateError('the store failed to read');
}

final class FakeDialer implements Dialer {
  final dialled = <String>[];

  @override
  Future<void> dial(String number) async => dialled.add(number);
}

final class FakeSyncTrigger implements SyncTrigger {
  var calls = 0;

  @override
  void syncSoon() => calls++;
}

final class FakeTelemetry implements Telemetry {
  final times = <Duration>[];

  @override
  void photoToAnswer(Duration elapsed) => times.add(elapsed);
}

final class FakeCaptureCamera implements CaptureCamera {
  FakeCaptureCamera({this.startsWith = CameraStart.started});

  final CameraStart startsWith;
  void Function(LumaFrame frame)? _onFrame;
  var starts = 0;
  var stops = 0;
  var pictures = 0;

  // Set to make the next takePicture() fail, as a real camera occasionally does.
  Object? takePictureError;

  @override
  Future<CameraStart> start(void Function(LumaFrame frame) onFrame) async {
    starts++;
    _onFrame = onFrame;
    return startsWith;
  }

  @override
  Widget preview() => const SizedBox(key: Key('fake-preview'));

  @override
  Future<String> takePicture() async {
    if (takePictureError case final error?) throw error;
    return '/cache/raw-${++pictures}.jpg';
  }

  @override
  Future<void> stop() async => stops++;

  // Sends one frame to the screen; FakeFrameCheck decides what's wrong with it.
  void frame() => _onFrame?.call(
    LumaFrame(bytes: Uint8List(16), width: 4, height: 4, rowStride: 4),
  );
}

final class FakeEvidencePhotos implements EvidencePhotos {
  FakeEvidencePhotos({this.free = 1 << 30});

  int free;
  final kept = <String>[];
  final discarded = <String>[];

  // Set to make the next keep() fail, as a compression failure would.
  Object? keepError;

  @override
  Future<int> freeBytes() async => free;

  @override
  Future<String> keep(String rawPath) async {
    if (keepError case final error?) throw error;
    final path = '/files/evidence/${kept.length + 1}.jpg';
    kept.add(path);
    return path;
  }

  @override
  Future<void> discard(String path) async => discarded.add(path);
}

final class FakeFrameCheck implements FrameQualityCheck {
  List<QualityProblem> next = const [];

  @override
  List<QualityProblem> problems({
    required Uint8List luma,
    required int width,
    required int height,
    required int rowStride,
  }) => next;
}

final class MutableClock implements Clock {
  DateTime time = DateTime.utc(2026, 9, 28, 8);

  @override
  DateTime now() => time;

  void pass(Duration d) => time = time.add(d);
}

final class FakeNotificationPermission implements NotificationPermission {
  FakeNotificationPermission({
    this.isGranted = false,
    this.grantsOnRequest = true,
  });

  bool isGranted;
  final bool grantsOnRequest;
  var requests = 0;

  // Set to make the next request() fail, as a plugin channel occasionally does.
  Object? requestError;

  @override
  Future<bool> granted() async => isGranted;

  @override
  Future<bool> request() async {
    requests++;
    if (requestError case final error?) throw error;
    isGranted = grantsOnRequest;
    return isGranted;
  }
}

final class FakeFollowUpTaps implements FollowUpTaps {
  FakeFollowUpTaps({this.launched});

  final CaseId? launched;
  final _taps = StreamController<CaseId>.broadcast();

  void tap(CaseId caseId) => _taps.add(caseId);

  @override
  Future<CaseId?> launchedWith() async => launched;

  @override
  Stream<CaseId> get taps => _taps.stream;
}

// A treated case, as the result screen leaves it: due three days after `at`.
Future<CaseId> treatedCase(
  InMemoryCaseEventStore store,
  SequentialIds ids,
  DateTime at,
) async {
  final cases = HandleCaseCommand(
    store: store,
    rules: testRules(),
    models: testModels(),
    clock: FixedClock(at),
    ids: ids,
    device: testDevice,
  );
  final caseId = ids.newCaseId();
  for (final command in [
    const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
    PresentDiagnosis(
      problemId: 'bacterial_leaf_blight',
      band: ConfidenceBand.verySure,
      presentedAt: at,
    ),
  ]) {
    await cases(caseId: caseId, profileId: testProfile.id, command: command);
  }
  return caseId;
}

// A case where the app never named a problem: the LAST diagnosis_presented has a null
// problemId, exactly as PresentResult writes for every abstain reason (task K4). `reason`
// distinguishes "not rice" (out of scope) from "not sure" (below the confidence floor) —
// the only place that distinction survives is the case's inference_recorded event.
Future<CaseId> abstainedCase(
  InMemoryCaseEventStore store,
  SequentialIds ids,
  DateTime at, {
  required AbstainReason reason,
}) async {
  final cases = HandleCaseCommand(
    store: store,
    rules: testRules(),
    models: testModels(),
    clock: FixedClock(at),
    ids: ids,
    device: testDevice,
  );
  final caseId = ids.newCaseId();
  final topId = reason == AbstainReason.outOfScope
      ? 'not_rice_leaf'
      : 'bacterial_leaf_blight';
  final topScore = reason == AbstainReason.outOfScope ? 0.7 : 0.3;
  for (final command in [
    const OpenCase(cropId: 'rice', unionId: 'fixture-union-1'),
    RecordInference(
      InferenceResult(
        modelVersion: 'placeholder-0.1.0',
        contentVersion: 'fixture-rice@0.1.0',
        candidates: [Candidate(topId, topScore)],
        band: ConfidenceBand.dontKnow,
        abstainReason: reason,
        observedSigns: const [],
        evidenceCount: 1,
      ),
    ),
    PresentDiagnosis(
      problemId: null,
      band: ConfidenceBand.dontKnow,
      presentedAt: at,
    ),
  ]) {
    await cases(caseId: caseId, profileId: testProfile.id, command: command);
  }
  return caseId;
}

// Closes an existing case (e.g. after treatedCase), for a khata row's "closed" pill.
Future<void> closeCase(
  InMemoryCaseEventStore store,
  SequentialIds ids,
  CaseId caseId,
  DateTime at,
) async {
  final cases = HandleCaseCommand(
    store: store,
    rules: testRules(),
    models: testModels(),
    clock: FixedClock(at),
    ids: ids,
    device: testDevice,
  );
  await cases(
    caseId: caseId,
    profileId: testProfile.id,
    command: const CloseCase(),
  );
}

const testPackKeys = [
  'loc.fixture_district',
  'loc.fixture_upazila',
  'loc.fixture_union_1',
  'loc.fixture_union_2',
  'ask.lesion_margin',
  'ask.leaf_closeup',
  'describe.part.leaf',
  'describe.part.whole_plant',
  'describe.symptom.margin_streaks',
  'describe.symptom.brown_spots',
  'describe.symptom.yellow_orange',
  'describe.symptom.stunted',
  'describe.q.spread_fast',
  'describe.q.neighbours_affected',
  'describe.q.rain_or_flood',
];

// Every line's text is "bn:<key>", so tests find copy without knowing Bangla. [texts]
// swaps in real words for a few keys, for a test that measures their fit.
PackCopy testCopy({
  List<String> extraKeys = const [],
  Map<String, ProblemCopy> problems = const {},
  String? callCentre = '16123',
  bool withDescribe = true,
  Map<String, String> texts = const {},
}) => PackCopy(
  contentVersion: 'fixture-rice@0.1.0',
  language: 'bn',
  callCentre: callCentre,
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
      key: CopyLine(key: key, text: texts[key] ?? 'bn:$key'),
  },
  problems: problems,
  images: {'photo.blb.1': photoUri('blb.1'), 'photo.blb.2': photoUri('blb.2')},
  describe: withDescribe ? testDescribeCopy() : null,
);

const testProfile = FarmerProfile(
  id: ProfileId('01920000-0000-7000-8000-0000000000f1'),
  enteredBy: ProfileRole.farmer,
  language: 'bn',
  unionId: 'fixture-union-1',
  cropId: 'rice',
);

final class FixedModel implements DiagnosisModel {
  FixedModel(this.scores);

  final Map<String, double> scores;

  @override
  String get modelVersion => 'placeholder-0.1.0';

  @override
  Future<ModelScores> score(ModelInput input) async =>
      ModelScores(modelVersion: modelVersion, scores: scores);
}

const confidentBlb = {
  'bacterial_leaf_blight': 0.9,
  'brown_spot': 0.05,
  'tungro': 0.03,
  'healthy': 0.01,
  'not_rice_leaf': 0.01,
};

// The other answers the result screen can give (flows §5.9–5.10).
const belowFloorScores = {
  'bacterial_leaf_blight': 0.3,
  'brown_spot': 0.28,
  'tungro': 0.22,
  'healthy': 0.12,
  'not_rice_leaf': 0.08,
};
const notRiceScores = {
  'not_rice_leaf': 0.7,
  'bacterial_leaf_blight': 0.1,
  'brown_spot': 0.1,
  'tungro': 0.05,
  'healthy': 0.05,
};
const healthyScores = {
  'healthy': 0.92,
  'bacterial_leaf_blight': 0.04,
  'brown_spot': 0.02,
  'tungro': 0.01,
  'not_rice_leaf': 0.01,
};

// A top answer with a real look-alike behind it, so "also maybe" shows (flows §5.4).
const lookAlikeScores = {
  'bacterial_leaf_blight': 0.55,
  'brown_spot': 0.35,
  'tungro': 0.05,
  'healthy': 0.03,
  'not_rice_leaf': 0.02,
};

// A second look at the lesion margin that settles a look-alike: with lookAlikeScores it
// combines to BLB at about 0.90, "very sure".
const sharpScores = {
  'bacterial_leaf_blight': 0.98,
  'brown_spot': 0.005,
  'tungro': 0.005,
  'healthy': 0.005,
  'not_rice_leaf': 0.005,
};

// The fixture pack's asks (content/packs/fixture-rice/rules/evidence_policy.yaml).
final testMarginAsk = EvidenceAsk(
  evidenceType: EvidenceType.lesionMargin,
  promptKey: 'ask.lesion_margin',
  exampleKey: 'photo.blb.2',
  between: {'bacterial_leaf_blight', 'brown_spot'},
);
final testLeafAsk = EvidenceAsk(
  evidenceType: EvidenceType.leafCloseup,
  promptKey: 'ask.leaf_closeup',
  exampleKey: 'photo.blb.1',
);

// Answers each photo with the next scores in turn, then repeats the last.
final class InTurnModel implements DiagnosisModel {
  InTurnModel(this.answers);

  final List<Map<String, double>> answers;
  var _next = 0;

  @override
  String get modelVersion => 'placeholder-0.1.0';

  @override
  Future<ModelScores> score(ModelInput input) async {
    final i = _next < answers.length ? _next : answers.length - 1;
    _next++;
    return ModelScores(modelVersion: modelVersion, scores: answers[i]);
  }
}

ModelRegistry testModelsInTurn(List<Map<String, double>> answers) =>
    InMemoryModelRegistry(
      activeVersion: 'placeholder-0.1.0',
      installed: {
        'placeholder-0.1.0': InstalledModel(
          model: InTurnModel(answers),
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      },
    );

ModelRegistry testModels([Map<String, double> scores = confidentBlb]) =>
    InMemoryModelRegistry(
      activeVersion: 'placeholder-0.1.0',
      installed: {
        'placeholder-0.1.0': InstalledModel(
          model: FixedModel(scores),
          calibration: const Calibration(
            temperature: 1,
            defaultFloor: 0.5,
            verySureAt: 0.85,
            fairlySureAt: 0.65,
          ),
        ),
      },
    );

final testBlbTreatment = TreatmentTemplate(
  treatmentId: 'blb_standard',
  problemId: 'bacterial_leaf_blight',
  steps: const [
    TreatmentStep(key: 'treatment.blb.step.drain', kind: StepKind.free),
    TreatmentStep(key: 'treatment.blb.step.remove', kind: StepKind.free),
    TreatmentStep(
      key: 'treatment.blb.step.copper',
      kind: StepKind.purchase,
      requiresWorkerConfirmation: true,
    ),
  ],
  doNotKeys: const ['treatment.blb.do_not.urea'],
  safetyKeys: const ['treatment.blb.safety.gloves'],
  actWithinKey: 'treatment.blb.act_within',
  followUpDays: 3,
);

AgronomyRules testRules() => FakeAgronomyRules(
  activeVersion: 'fixture-rice@0.1.0',
  packs: {
    'fixture-rice@0.1.0': CaseRules(
      modelEligible: {EvidenceType.leafCloseup, EvidenceType.lesionMargin},
      treatments: [testBlbTreatment],
      asks: [testMarginAsk],
      defaultAsk: testLeafAsk,
      describe: testDescribeRules,
      problemIds: const [
        'bacterial_leaf_blight',
        'brown_spot',
        'tungro',
        'healthy',
        'not_rice_leaf',
      ],
    ),
  },
);

// The fixture pack's describe rules (content/packs/fixture-rice/describe/rules.yaml).
final testDescribeRules = DescribeRules(
  floor: 0.5,
  fairlySureAt: 0.65,
  symptoms: [
    DescribeSymptom(
      id: 'margin_streaks',
      part: 'leaf',
      scores: const {
        'bacterial_leaf_blight': 0.6,
        'brown_spot': 0.15,
        'tungro': 0.15,
        'healthy': 0.1,
      },
    ),
    DescribeSymptom(
      id: 'brown_spots',
      part: 'leaf',
      scores: const {
        'brown_spot': 0.6,
        'bacterial_leaf_blight': 0.2,
        'tungro': 0.1,
        'healthy': 0.1,
      },
    ),
    DescribeSymptom(
      id: 'yellow_orange',
      part: 'leaf',
      scores: const {
        'tungro': 0.6,
        'bacterial_leaf_blight': 0.15,
        'brown_spot': 0.15,
        'healthy': 0.1,
      },
    ),
    DescribeSymptom(
      id: 'stunted',
      part: 'whole_plant',
      scores: const {
        'tungro': 0.7,
        'bacterial_leaf_blight': 0.1,
        'brown_spot': 0.1,
        'healthy': 0.1,
      },
    ),
  ],
  questions: [
    DescribeQuestion(
      id: 'spread_fast',
      yes: const {'bacterial_leaf_blight': 1.5, 'tungro': 1.3},
      no: const {'brown_spot': 1.3, 'healthy': 1.2},
    ),
    DescribeQuestion(
      id: 'neighbours_affected',
      yes: const {
        'bacterial_leaf_blight': 1.3,
        'tungro': 1.5,
        'brown_spot': 1.2,
      },
      no: const {'healthy': 1.5},
    ),
    DescribeQuestion(
      id: 'rain_or_flood',
      yes: const {'bacterial_leaf_blight': 1.6},
      no: const {'brown_spot': 1.2},
    ),
  ],
);

DescribeCopy testDescribeCopy() => DescribeCopy(
  parts: const [
    DescribePartCopy(
      id: 'leaf',
      nameKey: 'describe.part.leaf',
      icon: DescribeIcon.leaf,
    ),
    DescribePartCopy(
      id: 'whole_plant',
      nameKey: 'describe.part.whole_plant',
      icon: DescribeIcon.wholePlant,
    ),
  ],
  symptoms: [
    DescribeSymptomCopy(
      id: 'margin_streaks',
      part: 'leaf',
      nameKey: 'describe.symptom.margin_streaks',
      imageUri: photoUri('blb.1'),
    ),
    DescribeSymptomCopy(
      id: 'brown_spots',
      part: 'leaf',
      nameKey: 'describe.symptom.brown_spots',
      imageUri: photoUri('brown_spot.1'),
    ),
    DescribeSymptomCopy(
      id: 'yellow_orange',
      part: 'leaf',
      nameKey: 'describe.symptom.yellow_orange',
      imageUri: photoUri('tungro.1'),
    ),
    DescribeSymptomCopy(
      id: 'stunted',
      part: 'whole_plant',
      nameKey: 'describe.symptom.stunted',
      imageUri: photoUri('tungro.1'),
    ),
  ],
  questions: const [
    DescribeQuestionCopy(id: 'spread_fast', key: 'describe.q.spread_fast'),
    DescribeQuestionCopy(
      id: 'neighbours_affected',
      key: 'describe.q.neighbours_affected',
    ),
    DescribeQuestionCopy(id: 'rain_or_flood', key: 'describe.q.rain_or_flood'),
  ],
);

const testDevice = DeviceContext(
  organizationId: OrganizationId('01920000-0000-7000-8000-0000000000a1'),
  deviceId: DeviceId('01920000-0000-7000-8000-0000000000d1'),
);

Future<void> pumpApp(
  WidgetTester tester, {
  FakeVoice? voice,
  FakeDialer? dialer,
  PackCopy? copy,
  bool firstRun = false,
  InMemoryProfileStore? profiles,
  SequentialIds? ids,
  InMemoryCaseEventStore? store,
  // Overrides caseEventStoreProvider alone (F9: a store read that fails), leaving
  // mediaQueueProvider/syncBacklogProvider on the normal in-memory store.
  CaseEventStore? caseEventStore,
  FakeCaptureCamera? camera,
  FakeEvidencePhotos? photos,
  FakeFrameCheck? frameCheck,
  MutableClock? clock,
  AgronomyRules? rules,
  ModelRegistry? models,
  bool showTestModel = false,
  DeviceEnrolment? enrolment,
  FakeSyncTrigger? syncTrigger,
  String enrolmentCode = '',
  FakeTelemetry? telemetry,
  FakeReminderScheduler? reminders,
  FakeNotificationPermission? permission,
  FakeFollowUpTaps? followUpTaps,
}) async {
  final packCopy = copy ?? testCopy();
  final profileStore = profiles ?? InMemoryProfileStore();
  if (!firstRun) await profileStore.saveActive(testProfile);
  final events = store ?? InMemoryCaseEventStore();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeCopyProvider.overrideWithValue(packCopy),
        catalogueProvider.overrideWithValue(FakeCatalogue(packCopy)),
        showTestModelMarkerProvider.overrideWithValue(showTestModel),
        voiceProvider.overrideWithValue(voice ?? FakeVoice()),
        dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
        packPhotoProvider.overrideWithValue(testPhoto),
        profileStoreProvider.overrideWithValue(profileStore),
        idGeneratorProvider.overrideWithValue(ids ?? SequentialIds()),
        initialProfileProvider.overrideWithValue(firstRun ? null : testProfile),
        mediaQueueProvider.overrideWithValue(events),
        captureCameraProvider.overrideWithValue(camera ?? FakeCaptureCamera()),
        evidencePhotosProvider.overrideWithValue(
          photos ?? FakeEvidencePhotos(),
        ),
        frameQualityCheckProvider.overrideWithValue(
          frameCheck ?? FakeFrameCheck(),
        ),
        clockProvider.overrideWithValue(clock ?? MutableClock()),
        caseEventStoreProvider.overrideWithValue(caseEventStore ?? events),
        agronomyRulesProvider.overrideWithValue(rules ?? testRules()),
        modelRegistryProvider.overrideWithValue(models ?? testModels()),
        deviceContextProvider.overrideWithValue(testDevice),
        syncBacklogProvider.overrideWithValue(events),
        deviceEnrolmentProvider.overrideWithValue(
          enrolment ?? FakeDeviceEnrolment(),
        ),
        syncTriggerProvider.overrideWithValue(syncTrigger ?? FakeSyncTrigger()),
        enrolmentCodeProvider.overrideWithValue(enrolmentCode),
        if (telemetry != null) telemetryProvider.overrideWithValue(telemetry),
        reminderSchedulerProvider.overrideWithValue(
          reminders ?? FakeReminderScheduler(),
        ),
        notificationPermissionProvider.overrideWithValue(
          permission ?? FakeNotificationPermission(),
        ),
        if (followUpTaps != null)
          followUpTapsProvider.overrideWithValue(followUpTaps),
      ],
      child: const FasolApp(),
    ),
  );
  await tester.pumpAndSettle();
}

// Opens a route the way the app does, from outside any screen.
Future<void> go(WidgetTester tester, String route, {Object? extra}) async {
  ProviderScope.containerOf(
    tester.element(find.byType(FasolApp)),
  ).read(routerProvider).push(route, extra: extra);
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

// Walks the photo flow's in-between screens the quickest way: "থাক" at an ask, and
// skip incidence (phase-2b Task 7).
Future<void> settleToResult(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    final key = switch (location(tester)) {
      Routes.provisional => 'ask-enough',
      Routes.incidence => 'incidence-skip',
      _ => null,
    };
    if (key == null) return;
    // A screen may leave the button below the fold (incidence leads with the answer):
    // scroll to it first, as a farmer would.
    await tester.scrollUntilVisible(
      find.byKey(Key(key)),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }
}

String bn(String key) => 'bn:$key';

// The fixture pack's BLB and brown-spot copy, as the result screen reads it.
PackCopy resultCopy({Map<String, String> texts = const {}}) => testCopy(
  texts: texts,
  extraKeys: const [
    'problem.blb.name',
    'problem.blb.sign.margin',
    'problem.blb.ruled_out.brown_spot',
    'problem.brown_spot.name',
    'problem.brown_spot.sign.rings',
    'treatment.blb.step.drain',
    'treatment.blb.step.remove',
    'treatment.blb.step.copper',
    'treatment.blb.do_not.urea',
    'treatment.blb.safety.gloves',
    'treatment.blb.act_within',
  ],
  problems: {
    'bacterial_leaf_blight': ProblemCopy(
      problemId: 'bacterial_leaf_blight',
      nameKey: 'problem.blb.name',
      typicalSignsKeys: const ['problem.blb.sign.margin'],
      lookAlikes: const [
        LookAlike(
          problemId: 'brown_spot',
          whyKey: 'problem.blb.ruled_out.brown_spot',
        ),
      ],
    ),
    'brown_spot': ProblemCopy(
      problemId: 'brown_spot',
      nameKey: 'problem.brown_spot.name',
      typicalSignsKeys: const ['problem.brown_spot.sign.rings'],
      lookAlikes: const [],
    ),
  },
);

// A pack photo as tests see it: a keyed box, so a finder can tell which photo is on
// screen without decoding an image (phase-2a decision P2a-8).
Widget testPhoto(Uri uri) => SizedBox.expand(key: ValueKey(uri));

Uri photoUri(String name) => Uri.parse('asset:photos/$name.jpg');

GalleryPhoto galleryPhoto(String problemId, String name) => GalleryPhoto(
  key: 'photo.$name',
  problemId: problemId,
  imageUri: photoUri(name),
  credit: 'test',
);

// The fixture pack's three diseases with photos (amendment-04). The Gallery shows
// blb.1, brown_spot.1, tungro.1, blb.2, brown_spot.2.
PackCopy galleryCopy({String? callCentre = '16123'}) => testCopy(
  callCentre: callCentre,
  extraKeys: const [
    'problem.blb.name',
    'problem.blb.sign.margin',
    'problem.blb.description',
    'problem.brown_spot.name',
    'problem.brown_spot.sign.rings',
    'problem.brown_spot.description',
    'problem.tungro.name',
    'problem.tungro.sign.yellow_orange',
    'problem.tungro.description',
    'treatment.blb.step.drain',
    'treatment.blb.step.remove',
    'treatment.blb.step.copper',
  ],
  problems: {
    'bacterial_leaf_blight': ProblemCopy(
      problemId: 'bacterial_leaf_blight',
      nameKey: 'problem.blb.name',
      typicalSignsKeys: const ['problem.blb.sign.margin'],
      lookAlikes: const [],
      descriptionKey: 'problem.blb.description',
      photos: [
        galleryPhoto('bacterial_leaf_blight', 'blb.1'),
        galleryPhoto('bacterial_leaf_blight', 'blb.2'),
      ],
    ),
    'brown_spot': ProblemCopy(
      problemId: 'brown_spot',
      nameKey: 'problem.brown_spot.name',
      typicalSignsKeys: const ['problem.brown_spot.sign.rings'],
      lookAlikes: const [],
      descriptionKey: 'problem.brown_spot.description',
      photos: [
        galleryPhoto('brown_spot', 'brown_spot.1'),
        galleryPhoto('brown_spot', 'brown_spot.2'),
      ],
    ),
    'tungro': ProblemCopy(
      problemId: 'tungro',
      nameKey: 'problem.tungro.name',
      typicalSignsKeys: const ['problem.tungro.sign.yellow_orange'],
      lookAlikes: const [],
      descriptionKey: 'problem.tungro.description',
      photos: [galleryPhoto('tungro', 'tungro.1')],
    ),
  },
);

// Lays out the whole result list, so every section is on screen for finders.
void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 5000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}
