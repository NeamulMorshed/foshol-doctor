import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

import 'credential_store.dart';
import 'device_key.dart';

// The server refused enrolment; reason is one of the contract's rejection codes.
final class EnrolmentRejected implements Exception {
  const EnrolmentRejected(this.statusCode, this.reason);

  final int statusCode;
  final String reason;

  @override
  String toString() => 'EnrolmentRejected($statusCode, $reason)';
}

// POST /v1/devices/enrol (contracts/identity/v1). Enrolment is a user-facing step
// (Phase 1b first run), so a refusal is its own exception, not a SyncFailure.
final class EnrolmentClient {
  EnrolmentClient({required this.baseUrl, required http.Client httpClient})
    : _http = httpClient;

  final Uri baseUrl;
  final http.Client _http;

  Future<DeviceTokens> enrol({
    required DeviceContext device,
    required DeviceKey key,
    required String enrolmentCode,
    required String integrityToken,
  }) async {
    final http.Response response;
    try {
      response = await _http.post(
        baseUrl.resolve('/v1/devices/enrol'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode({
          'device_id': device.deviceId,
          'organization_id': device.organizationId,
          'public_key': base64Encode(await key.publicKeyDer()),
          'enrolment_code': enrolmentCode,
          'integrity_token': integrityToken,
        }),
      );
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
    final text = utf8.decode(response.bodyBytes);
    if (response.statusCode != 200) {
      throw EnrolmentRejected(response.statusCode, _reason(text));
    }
    return DeviceTokens.fromJson(jsonDecode(text) as Map<String, Object?>);
  }

  static String _reason(String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return body;
    }
    if (decoded is Map<String, Object?>) {
      return decoded['detail'] as String? ?? body;
    }
    return body;
  }
}
