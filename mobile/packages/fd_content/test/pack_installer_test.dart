import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:fd_application/fd_application.dart';
import 'package:fd_application/testing.dart';
import 'package:fd_content/fd_content.dart';
import 'package:test/test.dart';

final baseline = DirectoryPackSource(Directory('test/fixtures/baseline'));

// Signs offers the way `fasol-content sign` does.
final class Signer {
  Signer._(this._pair, this.publicKey);

  static Future<Signer> make() async {
    final pair = await Ed25519().newKeyPair();
    return Signer._(pair, (await pair.extractPublicKey()).bytes);
  }

  final SimpleKeyPair _pair;
  final List<int> publicKey;

  Future<PackOffer> offer(String version, Map<String, List<int>> files) async {
    final manifest = jsonEncode({
      'format': 1,
      'content_version': 'fixture-rice@$version',
      'pack_id': 'fixture-rice',
      'version': version,
      'min_app_version': '0.1.0',
      'files': [
        for (final MapEntry(key: path, value: bytes) in files.entries)
          {
            'path': path,
            'sha256': '${sha256.convert(bytes)}',
            'size': bytes.length,
          },
      ],
    });
    final signature = await Ed25519().sign(
      utf8.encode(manifest),
      keyPair: _pair,
    );
    return PackOffer(
      contentVersion: 'fixture-rice@$version',
      manifest: manifest,
      signature: base64Encode(signature.bytes),
    );
  }
}

// The baseline pack.json under a new version.
Future<Uint8List> packJson(String version) async {
  final json =
      jsonDecode(await baseline.readString('pack.json'))
          as Map<String, Object?>;
  return Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        ...json,
        'version': version,
        'content_version': 'fixture-rice@$version',
      }),
    ),
  );
}

void main() {
  late Directory root;
  late Signer signer;
  late DirectoryPackInstaller installer;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('fd_packs');
    addTearDown(() => root.delete(recursive: true));
    signer = await Signer.make();
    installer = DirectoryPackInstaller(root, publicKey: signer.publicKey);
  });

  Future<void> install(PackOffer offer, Map<String, List<int>> files) async {
    final manifest = (await installer.verify(offer))!;
    for (final file in manifest.files) {
      final staged = await installer.put(
        offer.contentVersion,
        file,
        Uint8List.fromList(files[file.path]!),
      );
      expect(staged, isTrue);
    }
    await installer.commit(offer.contentVersion, offer);
  }

  test('a key of the wrong length fails at construction', () {
    expect(
      () => DirectoryPackInstaller(root, publicKey: List.filled(31, 0)),
      throwsArgumentError,
    );
  });

  test(
    'a signature that is not 64 bytes gives PackRejected, not a crash',
    () async {
      final offer = await signer.offer('0.2.0', {
        'pack.json': await packJson('0.2.0'),
      });
      final truncated = PackOffer(
        contentVersion: offer.contentVersion,
        manifest: offer.manifest,
        signature: base64Encode(base64Decode(offer.signature).sublist(0, 63)),
      );

      expect(await installer.verify(truncated), isNull);
      expect(
        await UpdateContentPack(
          updates: FakeContentUpdates(offer: truncated),
          installer: installer,
          appVersion: '0.1.0',
        )(),
        isA<PackRejected>(),
      );
    },
  );

  test('a disk error becomes a SyncFailure, not a crash', () async {
    final offer = await signer.offer('0.2.0', {
      'pack.json': await packJson('0.2.0'),
    });
    final [file] = (await installer.verify(offer))!.files;
    // .staging must be a directory; as a plain file, staging can't create it.
    await File('${root.path}/.staging').writeAsString('not a directory');

    await expectLater(
      installer.put(offer.contentVersion, file, await packJson('0.2.0')),
      throwsA(isA<SyncFailure>()),
    );
  });

  test("a signed offer verifies; another key's does not", () async {
    final files = {'pack.json': await packJson('0.2.0')};

    expect(
      await installer.verify(await signer.offer('0.2.0', files)),
      isNotNull,
    );
    final stranger = await Signer.make();
    expect(
      await installer.verify(await stranger.offer('0.2.0', files)),
      isNull,
    );
  });

  test('a changed manifest does not verify', () async {
    final offer = await signer.offer('0.2.0', {
      'pack.json': await packJson('0.2.0'),
    });
    final tampered = PackOffer(
      contentVersion: offer.contentVersion,
      manifest: offer.manifest.replaceAll('0.1.0', '9.9.9'),
      signature: offer.signature,
    );

    expect(await installer.verify(tampered), isNull);
  });

  test('a path outside the pack is refused, even when signed', () async {
    expect(
      await installer.verify(
        await signer.offer('0.2.0', {
          '../escape.json': [1],
        }),
      ),
      isNull,
    );
  });

  test('bytes that do not match the manifest are not staged', () async {
    final offer = await signer.offer('0.2.0', {
      'pack.json': await packJson('0.2.0'),
    });
    final [file] = (await installer.verify(offer))!.files;

    expect(
      await installer.put(offer.contentVersion, file, Uint8List.fromList([0])),
      isFalse,
    );
  });

  test('a committed pack is on the shelf at the next start', () async {
    final files = {'pack.json': await packJson('0.2.0')};
    await install(await signer.offer('0.2.0', files), files);

    expect(await installer.isInstalled('fixture-rice@0.2.0'), isTrue);
    expect(DirectoryPackInstaller.installedPacks(root), hasLength(1));
    final shelf = await PackShelf.open([
      baseline,
      ...DirectoryPackInstaller.installedPacks(root),
    ], appVersion: '0.1.0');
    expect(PackAgronomyRules(shelf).activeVersion, 'fixture-rice@0.2.0');
  });

  test(
    'a clip an installed pack already has is copied, not downloaded',
    () async {
      final clip = [7, 7, 7];
      final clipPath = 'audio/${sha256.convert(clip)}.opus';
      final first = {'pack.json': await packJson('0.2.0'), clipPath: clip};
      await install(await signer.offer('0.2.0', first), first);

      final second = await signer.offer('0.3.0', {
        'pack.json': await packJson('0.3.0'),
        clipPath: clip,
      });
      final manifest = (await installer.verify(second))!;

      expect(
        await installer.reuse(
          second.contentVersion,
          manifest.files.singleWhere((f) => f.path == clipPath),
        ),
        isTrue,
      );
      expect(
        await installer.reuse(
          second.contentVersion,
          manifest.files.singleWhere((f) => f.path == 'pack.json'),
        ),
        isFalse,
      );
    },
  );

  test(
    'a photo an installed pack already has is copied, not downloaded',
    () async {
      final photo = [9, 9, 9];
      final photoPath = 'images/${sha256.convert(photo)}.jpg';
      final first = {'pack.json': await packJson('0.2.0'), photoPath: photo};
      await install(await signer.offer('0.2.0', first), first);

      final second = await signer.offer('0.3.0', {
        'pack.json': await packJson('0.3.0'),
        photoPath: photo,
      });
      final manifest = (await installer.verify(second))!;

      expect(
        await installer.reuse(
          second.contentVersion,
          manifest.files.singleWhere((f) => f.path == photoPath),
        ),
        isTrue,
      );
    },
  );
}
