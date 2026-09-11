import 'dart:convert';
import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:fd_platform/fd_platform.dart';

// The device's token pair, sealed with a Keystore key (Phase 1a Task 13 left this half
// for 1b).
final class PlatformCredentialStore implements CredentialStore {
  PlatformCredentialStore(this._platform);

  static const _name = 'device_tokens';

  final FdPlatform _platform;

  @override
  Future<DeviceTokens?> read() async {
    final Uint8List? bytes;
    try {
      bytes = await _platform.readSecret(_name);
    } catch (_) {
      // The sealed secret survived but can no longer be opened — its Keystore key
      // is gone, say. Treat it as absent so staff can re-enrol (Task 11 review
      // finding 2), instead of leaving Me stuck loading and sync throwing forever.
      await _deleteQuietly();
      return null;
    }
    if (bytes == null) return null;
    try {
      return DeviceTokens.fromJson(
        jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
      );
    } catch (_) {
      await _deleteQuietly();
      return null;
    }
  }

  Future<void> _deleteQuietly() async {
    try {
      await _platform.deleteSecret(_name);
    } catch (_) {
      // Best effort: read() already reports "absent" either way, so staff can
      // still retry enrolling even if the delete itself fails.
    }
  }

  @override
  Future<void> write(DeviceTokens tokens) => _platform.writeSecret(
    _name,
    Uint8List.fromList(utf8.encode(jsonEncode(tokens.toJson()))),
  );

  @override
  Future<void> clear() => _platform.deleteSecret(_name);
}
