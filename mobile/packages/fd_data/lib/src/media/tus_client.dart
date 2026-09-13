import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fd_application/fd_application.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;

final class TusUploadException extends SyncFailure {
  TusUploadException(this.statusCode, String step)
    : super('tus $step: HTTP $statusCode');

  final int statusCode;
}

// A minimal tus 1.0.0 client: create, HEAD to resume, PATCH in chunks (plan §11: the
// published Dart tus clients are stale, so this is ours).
final class TusClient implements MediaGateway {
  TusClient({
    required this.endpoint,
    required http.Client httpClient,
    this.chunkSize = 256 * 1024,
  }) : _http = httpClient;

  final Uri endpoint;
  final http.Client _http;
  final int chunkSize;

  static const _tus = {'Tus-Resumable': '1.0.0'};

  @override
  Future<void> upload(
    PendingMedia media, {
    required Future<void> Function(Uri uploadUrl) onCreated,
  }) async {
    final file = File(media.path);
    if (!file.existsSync()) throw MediaFileMissing(media.evidenceId);
    final length = await file.length();
    try {
      var url = media.uploadUrl;
      var offset = url == null ? null : await _serverOffset(url);
      if (url == null || offset == null) {
        url = await _create(media.evidenceId, length);
        await onCreated(url);
        offset = 0;
      }
      await _send(file, url, offset, length);
    } on http.ClientException catch (error) {
      throw SyncFailure('network error: ${error.message}');
    }
  }

  // Null when the server no longer knows the upload (expired or gone): start again.
  Future<int?> _serverOffset(Uri url) async {
    final response = await _http.head(url, headers: _tus);
    if (response.statusCode == 404 || response.statusCode == 410) return null;
    if (response.statusCode != 200) {
      throw TusUploadException(response.statusCode, 'HEAD');
    }
    final offsetHeader = response.headers['upload-offset'];
    if (offsetHeader == null) {
      throw TusUploadException(
        response.statusCode,
        'missing Upload-Offset header',
      );
    }
    return int.parse(offsetHeader);
  }

  Future<Uri> _create(EventId evidenceId, int length) async {
    final response = await _http.post(
      endpoint,
      headers: {
        ..._tus,
        'Upload-Length': '$length',
        'Upload-Metadata':
            'evidence_id ${base64Encode(utf8.encode(evidenceId))}',
      },
    );
    if (response.statusCode != 201) {
      throw TusUploadException(response.statusCode, 'POST');
    }
    final location = response.headers['location'];
    if (location == null) {
      throw TusUploadException(response.statusCode, 'missing Location header');
    }
    return endpoint.resolve(location);
  }

  Future<void> _send(File file, Uri url, int offset, int length) async {
    final raf = await file.open();
    try {
      while (offset < length) {
        await raf.setPosition(offset);
        final chunk = await raf.read(min(chunkSize, length - offset));
        final response = await _http.patch(
          url,
          headers: {
            ..._tus,
            'Upload-Offset': '$offset',
            'Content-Type': 'application/offset+octet-stream',
          },
          body: chunk,
        );
        if (response.statusCode != 204) {
          throw TusUploadException(response.statusCode, 'PATCH');
        }
        final offsetHeader = response.headers['upload-offset'];
        if (offsetHeader == null) {
          throw TusUploadException(
            response.statusCode,
            'missing Upload-Offset header',
          );
        }
        offset = int.parse(offsetHeader);
      }
    } finally {
      await raf.close();
    }
  }
}
