// What the team watches from day one (plan §9). Phase 1 reports crashes and the time
// from a kept photo to its answer; the other day-one metrics are buffered and synced
// from Phase 2. farmer_app binds Sentry.
abstract interface class Telemetry {
  void photoToAnswer(Duration elapsed);
}

final class NoTelemetry implements Telemetry {
  const NoTelemetry();

  @override
  void photoToAnswer(Duration elapsed) {}
}
