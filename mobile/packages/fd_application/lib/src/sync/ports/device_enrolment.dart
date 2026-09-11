// The server refused the enrolment code.
final class EnrolmentRefused implements Exception {
  const EnrolmentRefused(this.reason);

  final String reason;

  @override
  String toString() => 'EnrolmentRefused($reason)';
}

// Enrolling this device with a BRAC enrolment code (plan §6.1). The app works fully
// offline before this; its events queue and sync after (plan §4.3).
abstract interface class DeviceEnrolment {
  Future<bool> isEnrolled();

  // Throws EnrolmentRefused when the server says no, SyncFailure when it can't be reached.
  Future<void> enrol(String code);
}
