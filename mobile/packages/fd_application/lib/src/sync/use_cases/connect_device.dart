import '../ports/device_enrolment.dart';
import '../ports/sync_gateway.dart';

sealed class ConnectOutcome {
  const ConnectOutcome();
}

final class Connected extends ConnectOutcome {
  const Connected();
}

final class ConnectRefused extends ConnectOutcome {
  const ConnectRefused(this.reason);

  final String reason;
}

final class ConnectUnavailable extends ConnectOutcome {
  const ConnectUnavailable(this.message);

  final String message;
}

// The staff "connect this phone" step (phase-1b decision P1b-15).
final class ConnectDevice {
  const ConnectDevice({required this.enrolment});

  final DeviceEnrolment enrolment;

  Future<ConnectOutcome> call(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return const ConnectRefused('no code');
    try {
      await enrolment.enrol(trimmed);
      return const Connected();
    } on EnrolmentRefused catch (refused) {
      return ConnectRefused(refused.reason);
    } on SyncFailure catch (failure) {
      return ConnectUnavailable(failure.message);
    } catch (error) {
      // Anything the port doesn't document — a Keystore failure, a malformed
      // response — is not a refusal either: treat it as unavailable rather than
      // crash the connect flow (Task 11 review finding 2).
      return ConnectUnavailable('$error');
    }
  }
}
