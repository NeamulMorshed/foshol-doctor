import 'package:fd_application/fd_application.dart';

import 'credential_store.dart';
import 'device_key.dart';
import 'enrolment_client.dart';

// DeviceEnrolment over the enrolment client, the device key and the token store
// (plan §6.1). The server's refusal becomes the port's EnrolmentRefused.
final class DeviceEnrolmentService implements DeviceEnrolment {
  DeviceEnrolmentService({
    required this.client,
    required this.key,
    required this.store,
    required this.device,
    required this.integrityToken,
  });

  final EnrolmentClient client;
  final DeviceKey key;
  final CredentialStore store;
  final DeviceContext device;

  // Play Integrity is A7/A13's; until then only a local backend accepts 'local-dev'
  // (Phase 1a: enrolment fails closed elsewhere).
  final String integrityToken;

  @override
  Future<bool> isEnrolled() async => await store.read() != null;

  @override
  Future<void> enrol(String code) async {
    final DeviceTokens tokens;
    try {
      tokens = await client.enrol(
        device: device,
        key: key,
        enrolmentCode: code,
        integrityToken: integrityToken,
      );
    } on EnrolmentRejected catch (rejected) {
      throw EnrolmentRefused(rejected.reason);
    } on SyncFailure {
      rethrow;
    } catch (error) {
      // A Keystore failure signing the request, or a malformed 200 body: none of
      // these are documented by the client, but they're not a refusal either
      // (Task 11 review finding 2). Adapters translate their own exceptions into
      // SyncFailure so none crosses into the application layer.
      throw SyncFailure('enrolment failed: $error');
    }
    try {
      await store.write(tokens);
    } on SyncFailure {
      rethrow;
    } catch (error) {
      throw SyncFailure('enrolment failed: $error');
    }
  }
}
