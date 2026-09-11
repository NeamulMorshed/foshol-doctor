import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

import 'credential_store.dart';
import 'device_key.dart';

// No tokens, or the server refused the refresh: the device has to enrol again.
final class DeviceNotEnrolled extends SyncFailure {
  const DeviceNotEnrolled() : super('device not enrolled');
}

// Holds the device's token pair and refreshes it (decision P1a-3). One refresh at a
// time: a refresh token is single-use, and reusing one revokes the whole family.
final class AuthSession {
  AuthSession({
    required this.baseUrl,
    required http.Client httpClient,
    required this.store,
    required this.key,
    DateTime Function()? now,
    this.skew = const Duration(minutes: 1),
  }) : _http = httpClient,
       _now = now ?? DateTime.now;

  final Uri baseUrl;
  final CredentialStore store;
  final DeviceKey key;
  final Duration skew;
  final http.Client _http;
  final DateTime Function() _now;
  Future<void>? _refreshing;

  Future<String> accessToken() async {
    var tokens = await store.read();
    if (tokens == null) throw const DeviceNotEnrolled();
    if (!tokens.accessExpiresAt.isAfter(_now().toUtc().add(skew))) {
      await refresh();
      tokens = await store.read();
      if (tokens == null) throw const DeviceNotEnrolled();
    }
    return tokens.accessToken;
  }

  Future<void> refresh() =>
      _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<void> _refresh() async {
    final tokens = await store.read();
    if (tokens == null) throw const DeviceNotEnrolled();
    final signature = await key.sign(
      Uint8List.fromList(utf8.encode(tokens.refreshToken)),
    );
    final http.Response response;
    try {
      response = await _http.post(
        baseUrl.resolve('/v1/auth/refresh'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'refresh_token': tokens.refreshToken,
          'signature': base64Encode(signature),
        }),
      );
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
    if (response.statusCode == 401) {
      await store.clear();
      throw const DeviceNotEnrolled();
    }
    if (response.statusCode != 200) {
      throw SyncFailure('refresh: HTTP ${response.statusCode}');
    }
    await store.write(
      DeviceTokens.fromJson(
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>,
      ),
    );
  }
}
