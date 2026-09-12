import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'bootstrap/bootstrap.dart';
import 'bootstrap/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicences();
  if (AppConfig.sentryDsn.isEmpty) {
    runApp(await bootstrap());
    return;
  }
  await SentryFlutter.init((options) {
    options.dsn = AppConfig.sentryDsn;
    options.environment = AppConfig.flavor;
    options.release = 'farmer_app@${AppConfig.appVersion}';
    // No personal data leaves the phone with a crash report (PRD §20).
    options.sendDefaultPii = false;
  }, appRunner: () async => runApp(await bootstrap()));
}
