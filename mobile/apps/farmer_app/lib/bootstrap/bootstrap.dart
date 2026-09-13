import 'dart:async';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:fd_inference_litert/fd_inference_litert.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sentry_flutter/sentry_flutter.dart';

import 'asset_pack_source.dart';
import 'config.dart';
import 'file_evidence_photos.dart';
import 'local_notifications.dart';
import 'model_pack.dart';
import 'pack_voice.dart';
import 'platform_credential_store.dart';
import 'platform_device_key.dart';
import 'platform_dialer.dart';
import 'plugin_capture_camera.dart';
import 'rebuild_on_resume.dart';
import 'sentry_telemetry.dart';
import 'sync_scheduler.dart';

// The composition root: the only place that knows which adapter backs which port
// (amendment-01 rev 2 §3.1). Later tasks add their bindings here.
Future<Widget> bootstrap() async {
  final platform = FdPlatform();
  final files = await platform.filesDir();
  // One database for the whole app, in the files dir: Android Go clears the cache
  // (plan §3.2).
  final db = FasolDatabase.file(File('$files/fasol.sqlite'));
  final profiles = DriftProfileStore(db);
  final store = DriftCaseEventStore(db);
  final shelf = await PackShelf.open([
    AssetPackSource(rootBundle, 'assets/packs/baseline'),
    // Updates staged by the background worker become active here, at app start (P1b-18).
    ...DirectoryPackInstaller.installedPacks(Directory('$files/packs')),
  ], appVersion: AppConfig.appVersion);
  final catalogue = PackCatalogue(shelf);
  final copy = (await catalogue.forVersion(catalogue.activeVersion))!;
  final device = DeviceContext(
    organizationId: const OrganizationId(AppConfig.organizationId),
    deviceId: await DeviceIdentity.load(db),
  );
  final models = await loadModels(
    rootBundle,
    contentProblemIds: copy.problemIds,
    flavor: AppConfig.flavor,
    override: AppConfig.model,
    allowUngated: AppConfig.allowsUngatedModel,
  );
  // Opens the runner and pays its load cost once, off the startup path
  // (Task 4, plan §S1-4); a failure here is reported but never blocks
  // startup, and the first real `score` call just retries the open.
  SchedulerBinding.instance.addPostFrameCallback((_) {
    unawaited(_warmUpActiveModel(models));
  });

  final enrolment = DeviceEnrolmentService(
    client: EnrolmentClient(
      baseUrl: Uri.parse(AppConfig.apiUrl),
      httpClient: http.Client(),
    ),
    key: PlatformDeviceKey(platform),
    store: PlatformCredentialStore(platform),
    device: device,
    integrityToken: AppConfig.integrityToken,
  );
  final scheduler = WorkmanagerSyncScheduler();
  await scheduler.start();

  final notifications = LocalNotifications(
    backend: PluginNotificationsBackend(
      channelName:
          copy.line(UiKeys.notifyChannel)?.text ?? UiKeys.notifyChannel,
    ),
    title: copy.line(UiKeys.notifyTitle)?.text ?? UiKeys.notifyTitle,
    body: copy.line(UiKeys.notifyBody)?.text ?? UiKeys.notifyBody,
  );
  final rebuildReminders = RebuildReminders(
    store: store,
    scheduler: notifications,
    clock: const SystemClock(),
  );
  return ProviderScope(
    overrides: [
      catalogueProvider.overrideWithValue(catalogue),
      activeCopyProvider.overrideWithValue(copy),
      voiceProvider.overrideWithValue(
        PackVoice(
          platform: platform,
          speaksPlaceholders: AppConfig.speaksPlaceholders,
        ),
      ),
      dialerProvider.overrideWithValue(PlatformDialer(platform)),
      profileStoreProvider.overrideWithValue(profiles),
      idGeneratorProvider.overrideWithValue(UuidV7Ids()),
      initialProfileProvider.overrideWithValue(await profiles.activeProfile()),
      mediaQueueProvider.overrideWithValue(store),
      captureCameraProvider.overrideWithValue(PluginCaptureCamera()),
      evidencePhotosProvider.overrideWithValue(FileEvidencePhotos(platform)),
      frameQualityCheckProvider.overrideWithValue(const LaplacianFrameCheck()),
      clockProvider.overrideWithValue(const SystemClock()),
      caseEventStoreProvider.overrideWithValue(store),
      agronomyRulesProvider.overrideWithValue(PackAgronomyRules(shelf)),
      modelRegistryProvider.overrideWithValue(models),
      deviceContextProvider.overrideWithValue(device),
      showTestModelMarkerProvider.overrideWithValue(AppConfig.showsTestModel),
      syncBacklogProvider.overrideWithValue(store),
      deviceEnrolmentProvider.overrideWithValue(enrolment),
      syncTriggerProvider.overrideWithValue(scheduler),
      enrolmentCodeProvider.overrideWithValue(AppConfig.enrolmentCode),
      telemetryProvider.overrideWithValue(const SentryTelemetry()),
      reminderSchedulerProvider.overrideWithValue(notifications),
      rebuildRemindersProvider.overrideWithValue(rebuildReminders),
      notificationPermissionProvider.overrideWithValue(notifications),
      followUpTapsProvider.overrideWithValue(notifications),
    ],
    // Every app open rebuilds the reminders from the events (plan §3.2): after the first
    // frame and on each return to the foreground, never awaited, so a slow or failing
    // plugin never delays a screen (F9).
    child: RebuildOnResume(
      rebuild: rebuildReminders.call,
      child: const FasolApp(),
    ),
  );
}

// Opens the active model's runner ahead of the first real diagnosis, so
// that call doesn't also pay the load cost (plan §S1-4). A failure here is
// reported like any other fallback (S1-4) — never fatal: the app keeps
// running, and the first `score` call just retries the open itself.
Future<void> _warmUpActiveModel(ModelRegistry models) async {
  try {
    final installed = await models.forVersion(models.activeVersion);
    final model = installed?.model;
    if (model is LiteRtDiagnosisModel) {
      await model.warmUp();
    }
  } catch (e) {
    final reason = 'model warm-up failed: $e';
    Sentry.captureMessage(reason, level: SentryLevel.warning);
    debugPrint(reason);
  }
}
