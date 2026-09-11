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
    final bytes = await _platform.readSecret(_name);
    if (bytes == null) return null;
    return DeviceTokens.fromJson(
      jsonDecode(utf8.decode(bytes)) as Map<String, Object?>,
    );
  }

  @override
  Future<void> write(DeviceTokens tokens) => _platform.writeSecret(
    _name,
    Uint8List.fromList(utf8.encode(jsonEncode(tokens.toJson()))),
  );

  @override
  Future<void> clear() => _platform.deleteSecret(_name);
}
