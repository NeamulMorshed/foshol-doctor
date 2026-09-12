// Test support only: nothing in the app imports this.
import 'dart:io';

import 'package:flutter/services.dart';

// Loads the kit's font and Flutter's Material icons from disk, so golden images show
// real glyphs instead of the test font's boxes (phase-1c decision P1c-4). [kitRoot] is
// fd_ui_kit's directory, relative to the package whose tests are running.
Future<void> loadFasolFonts({required String kitRoot}) async {
  await _load('packages/fd_ui_kit/NotoSansBengali', [
    '$kitRoot/fonts/NotoSansBengali-Regular.ttf',
    '$kitRoot/fonts/NotoSansBengali-SemiBold.ttf',
  ]);
  // The flutter tool exports FLUTTER_ROOT to the tests it runs.
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    await _load('MaterialIcons', [
      '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ]);
    // fasolTheme's fontFamilyFallback resolves (via the theme's package: prefix) to
    // 'packages/fd_ui_kit/Roboto': Latin letters, ASCII digits and punctuation the
    // bundled Bangla font lacks (ruling R14).
    final materialFonts = '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _load('packages/fd_ui_kit/Roboto', [
      '$materialFonts/Roboto-Regular.ttf',
      '$materialFonts/Roboto-Medium.ttf',
      '$materialFonts/Roboto-Bold.ttf',
    ]);
  }
}

Future<void> _load(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    loader.addFont(
      File(path).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
    );
  }
  await loader.load();
}
