import 'dart:convert';

import 'package:fd_application/fd_application.dart';
import 'package:test/test.dart';

String manifestWith(String path) => jsonEncode({
  'format': 1,
  'content_version': 'fixture-rice@0.2.0',
  'pack_id': 'fixture-rice',
  'version': '0.2.0',
  'min_app_version': '0.1.0',
  'files': [
    {'path': path, 'sha256': 'a' * 64, 'size': 3},
  ],
});

void main() {
  test('a gallery photo named by its sha256 is a pack file', () {
    final path = 'images/${'b' * 64}.jpg';

    expect(VerifiedManifest.parse(manifestWith(path)).files.single.path, path);
  });

  test('a photo under any other name is refused', () {
    expect(
      () => VerifiedManifest.parse(manifestWith('images/photo.jpg')),
      throwsFormatException,
    );
    expect(
      () => VerifiedManifest.parse(manifestWith('images/${'b' * 64}.png')),
      throwsFormatException,
    );
  });
}
