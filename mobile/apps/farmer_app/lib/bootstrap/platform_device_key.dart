import 'dart:typed_data';

import 'package:fd_data/fd_data.dart';
import 'package:fd_platform/fd_platform.dart';

// The enrolment key in the Android Keystore (decision P1a-2); it never leaves it.
final class PlatformDeviceKey implements DeviceKey {
  PlatformDeviceKey(this._platform);

  final FdPlatform _platform;

  @override
  Future<Uint8List> publicKeyDer() => _platform.devicePublicKey();

  @override
  Future<Uint8List> sign(Uint8List message) => _platform.deviceSign(message);
}
