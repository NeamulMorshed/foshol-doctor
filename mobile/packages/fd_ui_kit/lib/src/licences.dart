import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// Where the app finds the font's licence (a package asset, so it carries the prefix).
const fontLicenceAsset = 'packages/fd_ui_kit/fonts/OFL.txt';

// The SIL Open Font License travels with the font it covers. Call once, before runApp.
void registerFontLicences([AssetBundle? bundle]) {
  LicenseRegistry.addLicense(() async* {
    final text = await (bundle ?? rootBundle).loadString(fontLicenceAsset);
    yield LicenseEntryWithLineBreaks(const ['Noto Sans Bengali'], text);
  });
}
