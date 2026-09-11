import 'package:fd_domain/fd_domain.dart';

// Who is writing: the enrolled device and its organisation. Set once by the
// composition root.
final class DeviceContext {
  const DeviceContext({required this.organizationId, required this.deviceId});

  final OrganizationId organizationId;
  final DeviceId deviceId;
}
