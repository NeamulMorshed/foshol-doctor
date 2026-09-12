import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_inference/fd_inference.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'asset_pack_source.dart';
import 'config.dart';
import 'file_evidence_photos.dart';
import 'model_pack.dart';
import 'pack_voice.dart';
import 'platform_credential_store.dart';
import 'platform_device_key.dart';
import 'platform_dialer.dart';
import 'plugin_capture_camera.dart';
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
  final models = StaticModelRegistry(await loadPlaceholderModel(rootBundle));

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
    ],
    child: const FasolApp(),
  );
}
