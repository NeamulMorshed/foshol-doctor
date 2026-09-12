import 'dart:convert';

import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Bundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key != fontLicenceAsset) throw FlutterError('no asset $key');
    return ByteData.sublistView(
      utf8.encode('SIL OPEN FONT LICENSE Version 1.1'),
    );
  }
}

void main() {
  test("the font's licence reaches the app's licence page", () async {
    registerFontLicences(_Bundle());

    final entries = await LicenseRegistry.licenses.toList();
    final ours = entries.where((e) => e.packages.contains('Noto Sans Bengali'));
    expect(ours, hasLength(1));
    expect(
      ours.single.paragraphs.map((p) => p.text).join(' '),
      contains('SIL OPEN FONT LICENSE'),
    );
  });
}
