import 'dart:convert';
import 'dart:io';

import 'package:fd_application/fd_application.dart';
import 'package:fd_data/fd_data.dart';
import 'package:fd_domain/fd_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const evidence = EventId('01920000-0000-7000-8000-000000000002');
final endpoint = Uri.parse('http://tus.test/v1/media/');

// A tiny in-memory tus server: one upload, whose offset moves with each PATCH.
final class FakeTusServer {
  final requests = <http.Request>[];
  final bytes = <int>[];
  var exists = false;
  int? failStatus;

  MockClient get client => MockClient((request) async {
    requests.add(request);
    if (failStatus case final status?) return http.Response('', status);
    switch (request.method) {
      case 'POST':
        exists = true;
        return http.Response(
          '',
          201,
          headers: {'location': '/v1/media/$evidence+mp'},
        );
      case 'HEAD':
        return exists
            ? http.Response(
                '',
                200,
                headers: {'upload-offset': '${bytes.length}'},
              )
            : http.Response('', 404);
      case 'PATCH':
        expect(request.headers['upload-offset'], '${bytes.length}');
        bytes.addAll(request.bodyBytes);
        return http.Response(
          '',
          204,
          headers: {'upload-offset': '${bytes.length}'},
        );
    }
    return http.Response('', 405);
  });
}

void main() {
  late Directory dir;
  late File photo;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('fd_data_tus');
    photo = File('${dir.path}/leaf.jpg')
      ..writeAsBytesSync(List.generate(10, (i) => i));
  });
  tearDown(() => dir.delete(recursive: true));

  test(
    'a new upload is created with the evidence id, then sent in chunks',
    () async {
      final server = FakeTusServer();
      final created = <Uri>[];

      await TusClient(
        endpoint: endpoint,
        httpClient: server.client,
        chunkSize: 4,
      ).upload(
        PendingMedia(evidenceId: evidence, path: photo.path),
        onCreated: (url) async => created.add(url),
      );

      final post = server.requests.first;
      expect(post.method, 'POST');
      expect(post.headers['tus-resumable'], '1.0.0');
      expect(post.headers['upload-length'], '10');
      expect(
        post.headers['upload-metadata'],
        'evidence_id ${base64Encode(utf8.encode(evidence))}',
      );
      expect(created, [Uri.parse('http://tus.test/v1/media/$evidence+mp')]);
      expect(
        [for (final r in server.requests.skip(1)) r.method],
        ['PATCH', 'PATCH', 'PATCH'],
      );
      expect(server.bytes, photo.readAsBytesSync());
    },
  );

  test('a known upload resumes from the server offset', () async {
    final server = FakeTusServer()
      ..exists = true
      ..bytes.addAll([0, 1, 2, 3]);

    await TusClient(
      endpoint: endpoint,
      httpClient: server.client,
      chunkSize: 4,
    ).upload(
      PendingMedia(
        evidenceId: evidence,
        path: photo.path,
        uploadUrl: Uri.parse('http://tus.test/v1/media/$evidence+mp'),
      ),
      onCreated: (_) async => fail('must not create a new upload'),
    );

    expect(
      [for (final r in server.requests) r.method],
      ['HEAD', 'PATCH', 'PATCH'],
    );
    expect(server.bytes, photo.readAsBytesSync());
  });

  test('an expired upload (HEAD 404) starts again', () async {
    final server = FakeTusServer();
    final created = <Uri>[];

    await TusClient(endpoint: endpoint, httpClient: server.client).upload(
      PendingMedia(
        evidenceId: evidence,
        path: photo.path,
        uploadUrl: Uri.parse('http://tus.test/v1/media/old'),
      ),
      onCreated: (url) async => created.add(url),
    );

    expect(
      [for (final r in server.requests) r.method],
      ['HEAD', 'POST', 'PATCH'],
    );
    expect(created, hasLength(1));
  });

  test(
    'a refused upload is a TusUploadException, which is a SyncFailure',
    () async {
      final server = FakeTusServer()..failStatus = 401;

      await expectLater(
        TusClient(endpoint: endpoint, httpClient: server.client).upload(
          PendingMedia(evidenceId: evidence, path: photo.path),
          onCreated: (_) async {},
        ),
        throwsA(
          isA<TusUploadException>().having(
            (e) => e.statusCode,
            'statusCode',
            401,
          ),
        ),
      );
    },
  );

  test('a missing file is MediaFileMissing', () async {
    await expectLater(
      TusClient(endpoint: endpoint, httpClient: FakeTusServer().client).upload(
        PendingMedia(evidenceId: evidence, path: '${dir.path}/nope.jpg'),
        onCreated: (_) async {},
      ),
      throwsA(isA<MediaFileMissing>()),
    );
  });

  test('a network error is a SyncFailure', () async {
    final client = MockClient((_) async => throw http.ClientException('down'));

    await expectLater(
      TusClient(endpoint: endpoint, httpClient: client).upload(
        PendingMedia(evidenceId: evidence, path: photo.path),
        onCreated: (_) async {},
      ),
      throwsA(isA<SyncFailure>()),
    );
  });
}
