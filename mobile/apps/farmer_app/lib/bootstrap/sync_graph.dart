import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:http/http.dart' as http;

import 'config.dart';
import 'platform_credential_store.dart';
import 'platform_device_key.dart';

// One sync pass's graph, built in WorkManager's background isolate (P1b-2). It opens the
// same database file as the app; WAL and busy_timeout keep either side from failing on
// the other's short locks (plan §3.2, spike S4).
final class SyncGraph {
  SyncGraph._(this._db, this._credentials, this._http, this._syncNow);

  static Future<SyncGraph> open(FdPlatform platform) async {
    final db = FasolDatabase.file(
      File('${await platform.filesDir()}/fasol.sqlite'),
    );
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
    );
  }

  final FasolDatabase _db;
  final CredentialStore _credentials;
  final http.Client _http;
  final SyncNow _syncNow;

  // One pass, once the device is enrolled. Before that, events wait (plan §4.3).
  Future<SyncReport?> run() async =>
      await _credentials.read() == null ? null : _syncNow();

  Future<void> close() async {
    _http.close();
    await _db.close();
  }
}
