import 'dart:async';

import 'package:fd_ui_kit/testing.dart';
import 'package:flutter_test/flutter_test.dart';

// Runs before every test file in this package: real glyphs for goldens (P1c-4).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadFasolFonts(kitRoot: '../fd_ui_kit');
  await testMain();
}
