import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:fd_platform/fd_platform.dart';

final class PlatformDialer implements Dialer {
  PlatformDialer(this._platform);

  final FdPlatform _platform;

  @override
  Future<void> dial(String number) => _platform.dial(number);
}
