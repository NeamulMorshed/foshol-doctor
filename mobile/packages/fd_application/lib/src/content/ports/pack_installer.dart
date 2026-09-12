import 'dart:convert';
import 'dart:typed_data';

import 'content_updates.dart';

final class PackFile {
  const PackFile({
    required this.path,
    required this.sha256,
    required this.size,
  });

  final String path;
  final String sha256;
  final int size;
}

// A manifest whose signature verified (contracts/content/v1/pack-manifest.schema.json).
final class VerifiedManifest {
  VerifiedManifest({
    required this.contentVersion,
    required this.minAppVersion,
    required List<PackFile> files,
  }) : files = List.unmodifiable(files);

  static final _contentVersion = RegExp(r'^[a-z0-9-]+@[0-9]+\.[0-9]+\.[0-9]+$');
  static final _version = RegExp(r'^[0-9]+\.[0-9]+\.[0-9]+$');
  static final _path = RegExp(
    r'^(pack\.json|audio/[0-9a-f]{64}\.opus|images/[0-9a-f]{64}\.jpg)$',
  );
  static final _sha = RegExp(r'^[0-9a-f]{64}$');

  // Anything but a format-1 manifest, including a path outside the pack or a content
  // version that could name another directory, is a FormatException.
  factory VerifiedManifest.parse(String manifest) {
    final json = jsonDecode(manifest);
    if (json is! Map<String, Object?> || json['format'] != 1) {
      throw const FormatException('not a format-1 pack manifest');
    }
    final contentVersion = json['content_version'];
    if (contentVersion is! String ||
        !_contentVersion.hasMatch(contentVersion)) {
      throw FormatException('bad content_version: $contentVersion');
    }
    final minAppVersion = json['min_app_version'];
    if (minAppVersion is! String || !_version.hasMatch(minAppVersion)) {
      throw FormatException('bad min_app_version: $minAppVersion');
    }
    final files = [
      for (final entry in (json['files'] as List?) ?? const [])
        switch (entry) {
          {
            'path': final String path,
            'sha256': final String sha,
            'size': final int size,
          }
              when _path.hasMatch(path) && _sha.hasMatch(sha) && size >= 0 =>
            PackFile(path: path, sha256: sha, size: size),
          _ => throw FormatException('bad manifest entry: $entry'),
        },
    ];
    if (files.isEmpty) throw const FormatException('a manifest lists files');
    return VerifiedManifest(
      contentVersion: contentVersion,
      minAppVersion: minAppVersion,
      files: files,
    );
  }

  final String contentVersion;

  // Checked against the app's own version before any file is downloaded.
  final String minAppVersion;
  final List<PackFile> files;
}

// Where installed packs live on the device. fd_content implements it.
abstract interface class PackInstaller {
  // The manifest, if its signature verifies against the pack-signing key; else null.
  Future<VerifiedManifest?> verify(PackOffer offer);

  Future<bool> isInstalled(String contentVersion);

  // Stages a file an installed pack already has. False when none does.
  Future<bool> reuse(String contentVersion, PackFile file);

  // Stages a downloaded file. False when its bytes don't match the manifest.
  Future<bool> put(String contentVersion, PackFile file, Uint8List bytes);

  // Moves the staged pack into place; the shelf reads it at the next app start
  // (decision P1b-18).
  Future<void> commit(String contentVersion, PackOffer offer);
}
