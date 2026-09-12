import 'dart:typed_data';

// The newest pack the server has for this app version (contracts/content/v1).
final class PackOffer {
  const PackOffer({
    required this.contentVersion,
    required this.manifest,
    required this.signature,
  });

  final String contentVersion;

  // The exact signed text of manifest.json. Verified before it is parsed.
  final String manifest;

  // Base64 Ed25519 over manifest's UTF-8 bytes.
  final String signature;
}

// The server side of pack updates. fd_data implements it: all network IO lives there
// (plan §3.1). Both calls throw SyncFailure when the answer can't be had.
abstract interface class ContentUpdates {
  // Null when the server has nothing this app version can read.
  Future<PackOffer?> latest({required String appVersion});

  Future<Uint8List> file(String sha256);
}
