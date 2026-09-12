import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:test/test.dart';

const version = 'fixture-rice@0.2.0';
final packSha = '1' * 64;
final clipSha = 'a' * 64;
final clipPath = 'audio/$clipSha.opus';
final packJson = Uint8List.fromList(utf8.encode('{"format":1}'));
final clip = Uint8List.fromList([1, 2, 3]);

String manifest({
  String path = 'pack.json',
  String contentVersion = version,
  String minAppVersion = '0.1.0',
}) => jsonEncode({
  'format': 1,
  'content_version': contentVersion,
  'pack_id': 'fixture-rice',
  'version': '0.2.0',
  'min_app_version': minAppVersion,
  'files': [
    {'path': path, 'sha256': packSha, 'size': packJson.length},
    {'path': clipPath, 'sha256': clipSha, 'size': clip.length},
  ],
});

PackOffer offer({String minAppVersion = '0.1.0'}) => PackOffer(
  contentVersion: version,
  manifest: manifest(minAppVersion: minAppVersion),
  signature: 'c2ln',
);

UpdateContentPack update(ContentUpdates updates, PackInstaller installer) =>
    UpdateContentPack(
      updates: updates,
      installer: installer,
      appVersion: '0.1.0',
    );

void main() {
  late FakeContentUpdates updates;

  setUp(() {
    updates = FakeContentUpdates(
      offer: offer(),
      files: {packSha: packJson, clipSha: clip},
    );
  });

  test('nothing newer on the server: nothing to do', () async {
    expect(
      await update(FakeContentUpdates(), InMemoryPackInstaller())(),
      isA<NoPackUpdate>(),
    );
  });

  test('a verified pack is downloaded, staged and committed', () async {
    final installer = InMemoryPackInstaller();

    final outcome = await update(updates, installer)();

    expect(
      outcome,
      isA<PackStaged>()
          .having((s) => s.contentVersion, 'contentVersion', version)
          .having(
            (s) => s.downloadedBytes,
            'downloadedBytes',
            packJson.length + clip.length,
          ),
    );
    expect(installer.installed[version]!.keys, {'pack.json', clipPath});
  });

  test('an installed version is not downloaded again', () async {
    final installer = InMemoryPackInstaller()..installed[version] = {};

    expect(await update(updates, installer)(), isA<NoPackUpdate>());
    expect(updates.downloaded, isEmpty);
  });

  test(
    'a manifest that does not verify is rejected, and nothing is kept',
    () async {
      final installer = InMemoryPackInstaller(trusts: false);

      expect(await update(updates, installer)(), isA<PackRejected>());
      expect(installer.installed, isEmpty);
      expect(updates.downloaded, isEmpty);
    },
  );

  test(
    'a file that does not match is rejected, and nothing is committed',
    () async {
      final installer = InMemoryPackInstaller(rejectsFiles: true);

      expect(await update(updates, installer)(), isA<PackRejected>());
      expect(installer.installed, isEmpty);
    },
  );

  test('a clip another installed pack has is copied, not downloaded', () async {
    final installer = InMemoryPackInstaller()
      ..installed['fixture-rice@0.1.0'] = {clipPath: clip};

    await update(updates, installer)();

    expect(updates.downloaded, [packSha]);
  });

  test(
    'a photo another installed pack has is copied, not downloaded',
    () async {
      final photoSha = 'b' * 64;
      final photoPath = 'images/$photoSha.jpg';
      final photo = Uint8List.fromList([4, 5, 6]);
      final withPhoto = FakeContentUpdates(
        offer: PackOffer(
          contentVersion: version,
          manifest: jsonEncode({
            'format': 1,
            'content_version': version,
            'pack_id': 'fixture-rice',
            'version': '0.2.0',
            'min_app_version': '0.1.0',
            'files': [
              {'path': 'pack.json', 'sha256': packSha, 'size': packJson.length},
              {'path': photoPath, 'sha256': photoSha, 'size': photo.length},
            ],
          }),
          signature: 'c2ln',
        ),
        files: {packSha: packJson, photoSha: photo},
      );
      final installer = InMemoryPackInstaller()
        ..installed['fixture-rice@0.1.0'] = {photoPath: photo};

      await update(withPhoto, installer)();

      expect(withPhoto.downloaded, [packSha]);
    },
  );

  test('no network is not a rejection', () async {
    expect(
      await update(
        FakeContentUpdates(offline: true),
        InMemoryPackInstaller(),
      )(),
      isA<PackUpdateUnavailable>(),
    );
  });

  test('a disk error gives PackUpdateUnavailable', () async {
    final installer = InMemoryPackInstaller(diskFails: true);

    expect(await update(updates, installer)(), isA<PackUpdateUnavailable>());
    expect(installer.installed, isEmpty);
  });

  test('a min_app_version newer than this app gives PackRejected', () async {
    final tooNew = FakeContentUpdates(
      offer: offer(minAppVersion: '9.9.9'),
      files: {packSha: packJson, clipSha: clip},
    );

    expect(
      await update(tooNew, InMemoryPackInstaller())(),
      isA<PackRejected>(),
    );
    expect(tooNew.downloaded, isEmpty);
  });

  group('VerifiedManifest.parse', () {
    test('reads the pack files', () {
      final parsed = VerifiedManifest.parse(manifest());
      expect(parsed.contentVersion, version);
      expect(parsed.minAppVersion, '0.1.0');
      expect([for (final f in parsed.files) f.path], ['pack.json', clipPath]);
    });

    test('refuses a path outside the pack', () {
      expect(
        () => VerifiedManifest.parse(manifest(path: '../../escape.json')),
        throwsFormatException,
      );
    });

    test('refuses a content version that could name a directory', () {
      expect(
        () => VerifiedManifest.parse(manifest(contentVersion: '../x@1.0.0')),
        throwsFormatException,
      );
    });

    test('refuses a min_app_version that is not major.minor.patch', () {
      expect(
        () => VerifiedManifest.parse(manifest(minAppVersion: '9')),
        throwsFormatException,
      );
    });
  });
}
