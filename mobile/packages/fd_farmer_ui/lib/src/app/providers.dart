import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/capture_camera.dart';
import '../platform/dialer.dart';
import '../platform/evidence_photos.dart';
import '../platform/follow_up_taps.dart';
import '../platform/notification_permission.dart';
import '../platform/sync_trigger.dart';
import '../platform/telemetry.dart';
import 'pack_photo.dart';

// Every port and device service a screen needs. farmer_app's bootstrap binds them
// (amendment-01 rev 2 §3.1); tests override them with fakes.
Never _unbound(String what) =>
    throw UnimplementedError('$what is bound in farmer_app/lib/bootstrap');

final catalogueProvider = Provider<Catalogue>((ref) => _unbound('Catalogue'));

// The active pack's copy, loaded before the first frame.
final activeCopyProvider = Provider<PackCopy>((ref) => _unbound('PackCopy'));

final voiceProvider = Provider<Voice>((ref) => _unbound('Voice'));

final dialerProvider = Provider<Dialer>((ref) => _unbound('Dialer'));

// How a screen shows a pack photo (phase-2a decision P2a-8). Tests swap in a plain box.
final packPhotoProvider = Provider<Widget Function(Uri uri)>(
  (ref) => packPhoto,
);

final profileStoreProvider = Provider<ProfileStore>(
  (ref) => _unbound('ProfileStore'),
);

final idGeneratorProvider = Provider<IdGenerator>(
  (ref) => _unbound('IdGenerator'),
);

// The profile stored on the device at launch; null means first run.
final initialProfileProvider = Provider<FarmerProfile?>(
  (ref) => _unbound('the stored profile'),
);

final activeProfileProvider = NotifierProvider<ActiveProfile, FarmerProfile?>(
  ActiveProfile.new,
);

class ActiveProfile extends Notifier<FarmerProfile?> {
  @override
  FarmerProfile? build() => ref.watch(initialProfileProvider);

  void set(FarmerProfile profile) => state = profile;
}

final completeFirstRunProvider = Provider(
  (ref) => CompleteFirstRun(
    profiles: ref.watch(profileStoreProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final mediaQueueProvider = Provider<MediaQueue>(
  (ref) => _unbound('MediaQueue'),
);

final captureCameraProvider = Provider<CaptureCamera>(
  (ref) => _unbound('CaptureCamera'),
);

final evidencePhotosProvider = Provider<EvidencePhotos>(
  (ref) => _unbound('EvidencePhotos'),
);

final frameQualityCheckProvider = Provider<FrameQualityCheck>(
  (ref) => _unbound('FrameQualityCheck'),
);

final clockProvider = Provider<Clock>((ref) => _unbound('Clock'));

final freeUpSpaceProvider = Provider(
  (ref) => FreeUpSpace(queue: ref.watch(mediaQueueProvider)),
);

final caseEventStoreProvider = Provider<CaseEventStore>(
  (ref) => _unbound('CaseEventStore'),
);

final agronomyRulesProvider = Provider<AgronomyRules>(
  (ref) => _unbound('AgronomyRules'),
);

final modelRegistryProvider = Provider<ModelRegistry>(
  (ref) => _unbound('ModelRegistry'),
);

final deviceContextProvider = Provider<DeviceContext>(
  (ref) => _unbound('DeviceContext'),
);

final handleCaseCommandProvider = Provider(
  (ref) => HandleCaseCommand(
    store: ref.watch(caseEventStoreProvider),
    rules: ref.watch(agronomyRulesProvider),
    models: ref.watch(modelRegistryProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
    device: ref.watch(deviceContextProvider),
  ),
);

final diagnosePhotoProvider = Provider(
  (ref) => DiagnosePhoto(
    profiles: ref.watch(profileStoreProvider),
    ids: ref.watch(idGeneratorProvider),
    cases: ref.watch(handleCaseCommandProvider),
    diagnose: DiagnoseEvidence(
      store: ref.watch(caseEventStoreProvider),
      rules: ref.watch(agronomyRulesProvider),
      models: ref.watch(modelRegistryProvider),
      clock: ref.watch(clockProvider),
      ids: ref.watch(idGeneratorProvider),
      device: ref.watch(deviceContextProvider),
    ),
  ),
);

final describeCaseProvider = Provider(
  (ref) => DescribeCase(
    profiles: ref.watch(profileStoreProvider),
    ids: ref.watch(idGeneratorProvider),
    cases: ref.watch(handleCaseCommandProvider),
    rules: ref.watch(agronomyRulesProvider),
    models: ref.watch(modelRegistryProvider),
  ),
);

final presentResultProvider = Provider(
  (ref) => PresentResult(
    cases: ref.watch(handleCaseCommandProvider),
    store: ref.watch(caseEventStoreProvider),
  ),
);

final readCaseProvider = Provider(
  (ref) => ReadCase(
    store: ref.watch(caseEventStoreProvider),
    rules: ref.watch(agronomyRulesProvider),
    models: ref.watch(modelRegistryProvider),
  ),
);

final nextDiagnosisStepProvider = Provider(
  (ref) => NextDiagnosisStep(
    read: ref.watch(readCaseProvider),
    models: ref.watch(modelRegistryProvider),
  ),
);

// dev and staging mark every result as coming from a test model (P1b-13).
final showTestModelMarkerProvider = Provider<bool>((ref) => false);

final syncBacklogProvider = Provider<SyncBacklog>(
  (ref) => _unbound('SyncBacklog'),
);

final deviceEnrolmentProvider = Provider<DeviceEnrolment>(
  (ref) => _unbound('DeviceEnrolment'),
);

final connectDeviceProvider = Provider(
  (ref) => ConnectDevice(enrolment: ref.watch(deviceEnrolmentProvider)),
);

final syncTriggerProvider = Provider<SyncTrigger>(
  (ref) => _unbound('SyncTrigger'),
);

// dev builds may prefill the staff enrolment code (--dart-define, P1b-15).
final enrolmentCodeProvider = Provider<String>((ref) => '');

final telemetryProvider = Provider<Telemetry>((ref) => const NoTelemetry());

final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => const _NoReminders(),
);

// One per app, so rebuilds queue behind each other (F7).
final rebuildRemindersProvider = Provider(
  (ref) => RebuildReminders(
    store: ref.watch(caseEventStoreProvider),
    scheduler: ref.watch(reminderSchedulerProvider),
    clock: ref.watch(clockProvider),
  ),
);

// Whether a case's follow-up is the phone's first: the reminders offer (P2b-14).
final isFirstFollowUpProvider = Provider(
  (ref) => IsFirstFollowUp(store: ref.watch(caseEventStoreProvider)),
);

// This farmer's due follow-ups: the Home card (row 5).
final dueFollowUpsProvider = FutureProvider.autoDispose<List<FollowUpCase>>((
  ref,
) async {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return const [];
  return DueFollowUps(
    store: ref.watch(caseEventStoreProvider),
    clock: ref.watch(clockProvider),
  )(profile.id);
});

// This farmer's khata: every diagnosis, newest first (task K4).
final listCasesProvider = FutureProvider.autoDispose<List<CaseSummary>>((
  ref,
) async {
  final profile = ref.watch(activeProfileProvider);
  if (profile == null) return const [];
  return ListCases(store: ref.watch(caseEventStoreProvider))(profile.id);
});

final notificationPermissionProvider = Provider<NotificationPermission>(
  (ref) => const NoNotificationPermission(),
);

final followUpTapsProvider = Provider<FollowUpTaps>(
  (ref) => const NoFollowUpTaps(),
);

// Until farmer_app binds local notifications, nothing is scheduled; the Home card still
// shows each due follow-up (F6).
final class _NoReminders implements ReminderScheduler {
  const _NoReminders();

  @override
  Future<bool> replaceAll(List<FollowUpReminder> reminders) async => false;
}
