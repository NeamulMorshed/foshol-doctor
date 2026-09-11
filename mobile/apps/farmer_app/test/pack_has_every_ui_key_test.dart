import 'dart:io';

import 'package:fd_content/fd_content.dart';
import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the fixture pack has text for every key the screens speak', () async {
    final shelf = await PackShelf.open([
      DirectoryPackSource(
        Directory('../../packages/fd_content/test/fixtures/baseline'),
      ),
    ], appVersion: '0.1.0');
    final copy = (await PackCatalogue(
      shelf,
    ).forVersion(shelf.active.contentVersion))!;

    expect([
      for (final key in UiKeys.all)
        if (copy.line(key) == null) key,
    ], isEmpty);
  });
}
