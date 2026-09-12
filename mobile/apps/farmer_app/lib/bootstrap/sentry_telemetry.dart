import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

// Every answer leaves a breadcrumb; one over the ~2 s budget (PRD §20) is also sent as a
// warning. Sentry keeps events offline and sends them when it can.
final class SentryTelemetry implements Telemetry {
  const SentryTelemetry();

  static const budget = Duration(seconds: 2);

  @override
  void photoToAnswer(Duration elapsed) {
    Sentry.addBreadcrumb(
      Breadcrumb(
        category: 'diagnosis',
        message: 'photo_to_answer',
        data: {'ms': elapsed.inMilliseconds},
      ),
    );
    if (elapsed > budget) {
      Sentry.captureMessage(
        'photo_to_answer over budget: ${elapsed.inMilliseconds} ms',
        level: SentryLevel.warning,
      );
    }
  }
}
