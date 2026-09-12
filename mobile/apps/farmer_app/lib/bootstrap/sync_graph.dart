import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:math' hide log;

import 'package:fd_application/fd_application.dart';
import 'package:fd_content/fd_content.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'platform_credential_store.dart';
import 'platform_device_key.dart';

// Null when raw is empty, or isn't a usable Ed25519 public key: a phone without a key
// should never download a pack, and a bad key must disable pack updates only, never
// sync as a whole (Task 14 review fix). A top-level function so it's testable without
// building the rest of the graph.
List<int>? decodePackPublicKey(String raw) {
  if (raw.isEmpty) return null;
  try {
    final key = base64Decode(raw);
    if (key.length != 32) {
      throw FormatException('wrong length: ${key.length} bytes');
    }
    return key;
  } on FormatException catch (error) {
    log(
      'FASOL_PACK_PUBLIC_KEY is not a usable Ed25519 key, pack updates are off: $error',
      name: 'fasol.sync',
    );
    return null;
  }
}

// One sync pass's graph, built in WorkManager's background isolate (P1b-2). It opens the
// same database file as the app; WAL and busy_timeout keep either side from failing on
// the other's short locks (plan §3.2, spike S4).
final class SyncGraph {
  SyncGraph._(
    this._db,
    this._credentials,
    this._http,
    this._syncNow,
    this._lease,
    this._leaseHolder,
    this._updatePack,
  );

  static Future<SyncGraph> open(FdPlatform platform) async {
    final files = await platform.filesDir();
    final db = FasolDatabase.file(File('$files/fasol.sqlite'));
    final store = DriftCaseEventStore(db);
    final device = DeviceContext(
      organizationId: const OrganizationId(AppConfig.organizationId),
      deviceId: await DeviceIdentity.load(db),
    );
    final credentials = PlatformCredentialStore(platform);
    final raw = http.Client();
    final api = Uri.parse(AppConfig.apiUrl);
    final authed = AuthenticatedClient(
      raw,
      AuthSession(
        baseUrl: api,
        httpClient: raw,
        store: credentials,
        key: PlatformDeviceKey(platform),
      ),
    );
    return SyncGraph._(
      db,
      credentials,
      raw,
      SyncNow(
        push: PushPendingEvents(
          outbox: store,
          gateway: SyncPushClient(
            baseUrl: api,
            httpClient: authed,
            authHeaders: const {},
          ),
          device: device,
        ),
        upload: UploadPendingMedia(
          queue: store,
          gateway: TusClient(
            endpoint: Uri.parse(AppConfig.tusUrl),
            httpClient: authed,
          ),
        ),
        pull: ApplyPulledEvents(
          gateway: SyncPullClient(baseUrl: api, httpClient: authed),
          store: store,
        ),
      ),
      SyncLease(db),
      // Distinguishes this run from a concurrent one on the same file; no cross-process
      // uniqueness guarantee needed, just enough entropy that two engines racing to open
      // WorkManager's periodic and one-off tasks never collide (Task 11 review finding 1).
      '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 31)}',
      switch (decodePackPublicKey(AppConfig.packPublicKey)) {
        null => null,
        final key => UpdateContentPack(
          updates: ManifestClient(baseUrl: api, httpClient: authed),
          installer: DirectoryPackInstaller(
            Directory('$files/packs'),
            publicKey: key,
          ),
          appVersion: AppConfig.appVersion,
        ),
      },
    );
  }

  final FasolDatabase _db;
  final CredentialStore _credentials;
  final http.Client _http;
  final SyncNow _syncNow;
  final SyncLease _lease;
  final String _leaseHolder;
  final UpdateContentPack? _updatePack;

  // One pass, once the device is enrolled and no other pass already holds the lease;
  // then any newer signed pack is staged for the next app start (plan §4.3, P1b-18).
  // WorkManager can run the periodic and one-off tasks concurrently, each in its own
  // engine and its own AuthSession; without this, a losing pass's reused refresh token
  // would revoke the whole family and unenrol the device (Task 11 review finding 1).
  // Before enrolment, events wait (plan §4.3); a sealed secret this run can't open is
  // absent, not a crash (PlatformCredentialStore, finding 2).
  Future<SyncReport?> run() async {
    if (await _credentials.read() == null) return null;
    if (!await _lease.acquire(_leaseHolder)) return null;
    try {
      final report = await _syncNow();
      // Push and pull already ran: a pack failure — a bad signature, a full disk, or
      // anything else — must never fail the pass, or WorkManager retries the whole
      // thing, including events and media that already succeeded (Task 14 review
      // finding 1).
      try {
        await _updatePack?.call();
      } catch (error, stackTrace) {
        log(
          'pack update failed, will retry next pass: $error',
          name: 'fasol.sync',
          error: error,
          stackTrace: stackTrace,
        );
      }
      return report;
    } finally {
      await _lease.release(_leaseHolder);
    }
  }

  Future<void> close() async {
    _http.close();
    await _db.close();
  }
}
