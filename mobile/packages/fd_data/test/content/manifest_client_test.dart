import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

final api = Uri.parse('http://api.test');
final sha = 'ab' * 32;

ManifestClient client(Future<http.Response> Function(http.Request) answer) =>
    ManifestClient(baseUrl: api, httpClient: MockClient(answer));

void main() {
  test('reads an offer, asking for this app version', () async {
    late Uri asked;
    final offer = (await client((request) async {
      asked = request.url;
      return http.Response(
        jsonEncode({
          'content_version': 'fixture-rice@0.2.0',
          'manifest': '{"format":1}\n',
          'signature': 'c2ln',
        }),
        200,
      );
    }).latest(appVersion: '0.1.0'))!;

    expect(asked.path, '/v1/manifest');
    expect(asked.queryParameters, {'app_version': '0.1.0'});
    expect(
      (offer.contentVersion, offer.manifest, offer.signature),
      ('fixture-rice@0.2.0', '{"format":1}\n', 'c2ln'),
    );
  });

  test('204 means nothing newer', () async {
    expect(
      await client(
        (_) async => http.Response('', 204),
      ).latest(appVersion: '0.1.0'),
      isNull,
    );
  });

  test('a server error or a broken body is a SyncFailure', () async {
    await expectLater(
      client((_) async => http.Response('', 500)).latest(appVersion: '0.1.0'),
      throwsA(isA<SyncFailure>()),
    );
    await expectLater(
      client(
        (_) async => http.Response('not json', 200),
      ).latest(appVersion: '0.1.0'),
      throwsA(isA<SyncFailure>()),
    );
  });

  test('no network is a SyncFailure', () async {
    await expectLater(
      client(
        (_) async => throw http.ClientException('offline'),
      ).latest(appVersion: '0.1.0'),
      throwsA(isA<SyncFailure>()),
    );
  });

  test('downloads a file by its hash', () async {
    late Uri asked;
    final bytes = await client((request) async {
      asked = request.url;
      return http.Response.bytes([1, 2, 3], 200);
    }).file(sha);

    expect(asked.path, '/v1/content/files/$sha');
    expect(bytes, [1, 2, 3]);
  });

  test('a missing file is a SyncFailure', () async {
    await expectLater(
      client((_) async => http.Response('', 404)).file(sha),
      throwsA(isA<SyncFailure>()),
    );
  });
}
