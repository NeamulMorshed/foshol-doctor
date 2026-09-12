import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:cryptography/cryptography.dart';
import 'package:fd_application/fd_application.dart';

import 'pack_source.dart';

// Installed pack updates under one directory (decision P1b-18):
//   <root>/<content_version>/          a committed pack: pack.json, audio/, manifest.*
//   <root>/.staging/<content_version>/ a pack being downloaded
// A pack moves into place only when every file is there and checked.
final class DirectoryPackInstaller implements PackInstaller {
  // Checked eagerly: a wrong-length key would otherwise throw ArgumentError from
  // inside Ed25519().verify on every sync pass instead of failing once, here, at
  // startup (Task 14 review fix).
  DirectoryPackInstaller(this.root, {required List<int> publicKey})
    : _publicKey = publicKey.length == 32
          ? SimplePublicKey(publicKey, type: KeyPairType.ed25519)
          : throw ArgumentError.value(
              publicKey.length,
              'publicKey.length',
              'an Ed25519 public key is 32 bytes',
            );

  static const _staging = '.staging';

  final Directory root;
  final SimplePublicKey _publicKey;

  // The committed packs, for PackShelf.open at app start.
  static List<DirectoryPackSource> installedPacks(Directory root) => [
    if (root.existsSync())
      for (final dir in root.listSync().whereType<Directory>())
        if (!dir.path.endsWith('${Platform.pathSeparator}$_staging') &&
            File('${dir.path}/pack.json').existsSync())
          DirectoryPackSource(dir),
  ];

  // offer.signature is unsigned server input: a bad base64 string is a
  // FormatException, and a signature that decodes but isn't 64 bytes is a StateError
  // from inside the Ed25519 check (Task 14 review fix). Either way, it just doesn't
  // verify.
  @override
  Future<VerifiedManifest?> verify(PackOffer offer) async {
    try {
      final verified = await Ed25519().verify(
        utf8.encode(offer.manifest),
        signature: Signature(
          base64Decode(offer.signature),
          publicKey: _publicKey,
        ),
      );
      return verified ? VerifiedManifest.parse(offer.manifest) : null;
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    } on StateError {
      return null;
    }
  }

  @override
  Future<bool> isInstalled(String contentVersion) =>
      Directory(_committed(contentVersion)).exists();

  // Clips and photos are named by their content, so only they are shared between packs.
  @override
  Future<bool> reuse(String contentVersion, PackFile file) async {
    if (!file.path.startsWith('audio/') && !file.path.startsWith('images/')) {
      return false;
    }
    try {
      for (final pack in installedPacks(root)) {
        final source = File('${pack.root.path}/${file.path}');
        if (await source.exists()) {
          final target = File('${_staged(contentVersion)}/${file.path}');
          await target.parent.create(recursive: true);
          await source.copy(target.path);
          return true;
        }
      }
      return false;
    } on FileSystemException catch (error) {
      throw SyncFailure('pack storage: ${error.message}');
    }
  }

  @override
  Future<bool> put(
    String contentVersion,
    PackFile file,
    Uint8List bytes,
  ) async {
    if (bytes.length != file.size ||
        '${sha256.convert(bytes)}' != file.sha256) {
      return false;
    }
    try {
      final target = File('${_staged(contentVersion)}/${file.path}');
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes, flush: true);
      return true;
    } on FileSystemException catch (error) {
      throw SyncFailure('pack storage: ${error.message}');
    }
  }

  @override
  Future<void> commit(String contentVersion, PackOffer offer) async {
    try {
      final staged = Directory(_staged(contentVersion));
      await File('${staged.path}/manifest.json').writeAsString(offer.manifest);
      await File('${staged.path}/manifest.sig').writeAsString(offer.signature);
      await staged.rename(_committed(contentVersion));
    } on FileSystemException catch (error) {
      throw SyncFailure('pack storage: ${error.message}');
    }
  }

  String _staged(String contentVersion) =>
      '${root.path}/$_staging/$contentVersion';

  String _committed(String contentVersion) => '${root.path}/$contentVersion';
}
