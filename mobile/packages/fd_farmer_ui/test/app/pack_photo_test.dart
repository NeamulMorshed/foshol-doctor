import 'package:fd_farmer_ui/fd_farmer_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an asset: URI resolves to an AssetImage', () {
    const path = 'assets/packs/baseline/images/a.jpg';
    final widget = packPhoto(Uri(scheme: 'asset', path: path));

    expect(widget, isA<Image>());
    final image = widget as Image;
    expect(
      image.image,
      isA<AssetImage>().having((i) => i.assetName, 'assetName', path),
    );
    expect(image.fit, BoxFit.contain);
  });

  test('a file: URI resolves to a FileImage', () {
    const path = '/data/packs/p/images/a.jpg';
    final widget = packPhoto(Uri.file(path));

    expect(widget, isA<Image>());
    final image = widget as Image;
    expect(
      image.image,
      isA<FileImage>().having((i) => i.file.path, 'file.path', path),
    );
  });
}
