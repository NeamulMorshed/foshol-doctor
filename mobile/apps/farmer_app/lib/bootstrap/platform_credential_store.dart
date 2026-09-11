import 'dart:convert';

import 'package:fd_data/fd_data.dart';
import 'package:fd_platform/fd_platform.dart';
import 'package:flutter/services.dart';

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
    } catch (error) {
      // fd_platform tells apart "the key that sealed this can no longer open it"
      // (secret_unreadable — lost, rotated away, or invalidated) from every other
      // Keystore or I/O error (Task 11 review round 2). Only the former means the
      // secret is gone for good, so only that one deletes it and reports absent —
      // staff can then re-enrol. Anything else is transient: report absent too
      // (this pass is skipped), but leave the sealed file for the next attempt.
      if (error is PlatformException && error.code == 'secret_unreadable') {
        await _deleteQuietly();
      }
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
