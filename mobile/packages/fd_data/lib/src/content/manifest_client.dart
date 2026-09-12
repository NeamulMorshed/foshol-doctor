import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:http/http.dart' as http;

// GET /v1/manifest and GET /v1/content/files/{sha256} (contracts/content/v1). Anything
// but a good answer becomes a SyncFailure, so a bad response never crashes the
// background worker (the Phase 1a fix wave's rule).
final class ManifestClient implements ContentUpdates {
  ManifestClient({required this.baseUrl, required http.Client httpClient})
    : _http = httpClient;

  final Uri baseUrl;
  final http.Client _http;

  @override
  Future<PackOffer?> latest({required String appVersion}) async {
    final response = await _get(
      baseUrl
          .resolve('/v1/manifest')
          .replace(queryParameters: {'app_version': appVersion}),
    );
    if (response.statusCode == 204) return null;
    if (response.statusCode != 200) {
      throw SyncFailure('manifest: HTTP ${response.statusCode}');
    }
    try {
      final json =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
      return PackOffer(
        contentVersion: json['content_version']! as String,
        manifest: json['manifest']! as String,
        signature: json['signature']! as String,
      );
    } on Object {
      throw const SyncFailure('manifest: malformed response');
    }
  }

  @override
  Future<Uint8List> file(String sha256) async {
    final response = await _get(baseUrl.resolve('/v1/content/files/$sha256'));
    if (response.statusCode != 200) {
      throw SyncFailure('pack file $sha256: HTTP ${response.statusCode}');
    }
    return response.bodyBytes;
  }

  Future<http.Response> _get(Uri url) async {
    try {
      return await _http.get(url);
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
  }
}
